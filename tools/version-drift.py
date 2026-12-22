#!/usr/bin/env python3
"""Compare the newest agent version in the corpus with the newest release.

The script prints a Markdown table with one row for each agent of corpus/:
the newest version that a screen or coverage.yaml names, the newest
release, and the number of releases between the two. An agent with no
public release list has "no source" in its row.

"Newest release" is the npm tag "latest", the version that PyPI shows, the
newest GitHub release that is not a pre-release, or the build in the Cursor
install script. The count has no pre-releases, except for an agent whose
newest release is one itself.

Caution: a version is not a measurement. A new release can draw the same
screens. Measure before you change a fact.

Run: python3 -I tools/version-drift.py [--root DIR] [--from DIR] [AGENT ...]
--from DIR reads DIR/AGENT.json (or .txt for the install script) and uses
no network. The test uses it.
Exit status: 0 when each source gave a version, 1 when a source failed.
"""

import argparse
import json
import re
import sys
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

# The install source of each agent, as .github/workflows/scenarios.yml
# installs it. The agents that are not here come from an install script that
# has no list of releases.
SOURCES = {
    "agy": ("github", "google-antigravity/antigravity-cli"),
    "aider": ("pypi", "aider-chat"),
    "amp": ("npm", "@ampcode/cli"),
    "auggie": ("npm", "@augmentcode/auggie"),
    "claude": ("npm", "@anthropic-ai/claude-code"),
    "cline": ("npm", "cline"),
    "codebuddy": ("npm", "@tencent-ai/codebuddy-code"),
    "codebuff": ("npm", "codebuff"),
    "codex": ("npm", "@openai/codex"),
    "continue": ("npm", "@continuedev/cli"),
    "copilot": ("npm", "@github/copilot"),
    "crush": ("npm", "@charmland/crush"),
    "cursor": ("script", "https://cursor.com/install"),
    "droid": ("npm", "@factory/cli"),
    "everycode": ("npm", "@just-every/code"),
    "gemini": ("npm", "@google/gemini-cli"),
    "goose": ("github", "block/goose"),
    "gptme": ("pypi", "gptme"),
    "iflow": ("npm", "@iflow-ai/iflow-cli"),
    "kilo": ("npm", "@kilocode/cli"),
    "letta": ("npm", "@letta-ai/letta-code"),
    "neovate": ("npm", "@neovate/code"),
    "opencode": ("npm", "opencode-ai"),
    "opencode2": ("npm", "@opencode/cli"),
    "openhands": ("pypi", "openhands"),
    "qoder": ("npm", "@qoder-ai/qodercli"),
    "qwen": ("npm", "@qwen-code/qwen-code"),
    "vibe": ("pypi", "mistral-vibe"),
}
URLS = {
    "npm": "https://registry.npmjs.org/{}",
    "pypi": "https://pypi.org/pypi/{}/json",
    "github": "https://api.github.com/repos/{}/releases?per_page=100",
    "script": "{}",
}
# "agent_version: V", "- version: V" and "- {version: V, date: D}".
IN_CORPUS = re.compile(
    r"""^(?:agent_version|\s*(?:-\s*)?(?:\{(?:[^}\n]*,)?\s*)?version):\s*["']?([0-9][^"'\s#,}]*)""", re.M
)
CURSOR_BUILD = re.compile(r"\b(20[0-9]{2}\.[0-9]{2}\.[0-9]{2}-[0-9a-f]{7,})\b")
VERSION = re.compile(r"[0-9]+(?:\.[0-9]+)+(?:[-+][0-9A-Za-z.+-]+)?$")


def key(version: str) -> tuple:
    """Sort key: the numbers, then pre-release, release, post-release. The
    numbers in a suffix compare as numbers, so beta.9 is before beta.10."""
    core, suffix = re.match(r"([0-9]+(?:\.[0-9]+)*)([^+]*)", version).groups()
    rank = 1 if not suffix else 2 if re.match(r"[-.]?post", suffix) else 0
    parts = [(0, int(p), "") if p.isdigit() else (1, 0, p) for p in re.findall(r"[0-9]+|[A-Za-z]+", suffix)]
    return tuple(int(n) for n in core.split(".")), rank, parts


def is_pre(version: str) -> bool:
    return key(version)[1] == 0


def newest_in_corpus(folder: Path) -> str:
    found = []
    for path in [folder / "coverage.yaml", *sorted((folder / "screens").glob("*.yaml"))]:
        found += IN_CORPUS.findall(path.read_text("utf-8")) if path.is_file() else []
    return max(found, key=key, default="")


def read(agent: str, kind: str, name: str, folder: Path | None) -> str:
    if folder:
        return (folder / f"{agent}.{'txt' if kind == 'script' else 'json'}").read_text("utf-8")
    headers = {"User-Agent": "version-drift"}
    if kind == "npm":
        # The short form of the package document.
        headers["Accept"] = "application/vnd.npm.install-v1+json"
    req = urllib.request.Request(URLS[kind].format(name), headers=headers)
    with urllib.request.urlopen(req, timeout=30) as res:
        return res.read().decode("utf-8")


def releases(kind: str, text: str) -> tuple[str, list[str], bool]:
    """The newest release, the versions that the source lists, and True when
    this is the full list. One GitHub answer has 100 releases at most."""
    if kind == "script":
        newest = CURSOR_BUILD.search(text)
        if not newest:
            raise ValueError("no build in the install script")
        return newest.group(1), [], False
    doc = json.loads(text)
    if kind == "npm":
        return doc["dist-tags"]["latest"], list(doc["versions"]), True
    if kind == "pypi":
        return doc["info"]["version"], [v for v, files in doc["releases"].items() if files], True
    tags = [r["tag_name"].lstrip("v") for r in doc if not r["prerelease"] and not r["draft"]]
    tags = [t for t in tags if VERSION.fullmatch(t)]
    if not tags:
        raise ValueError("no release with a version")
    return max(tags, key=key), tags, len(doc) < 100


def behind(have: str, newest: str, versions: list[str], full: bool) -> str:
    if not have:
        return ""
    if key(have) >= key(newest):
        return "0"
    if not versions:
        return "not known"
    between = [
        v
        for v in versions
        if v[:1].isdigit() and key(have) < key(v) <= key(newest) and (is_pre(newest) or not is_pre(v))
    ]
    # A part of the list is sufficient when it goes back to the corpus version.
    short = not full and all(key(v) > key(have) for v in versions)
    return f"{len(between)}{' or more' if short else ''}"


def row(agent: str, root: Path, folder: Path | None) -> tuple[str, bool]:
    have = newest_in_corpus(root / "corpus" / agent)
    if agent not in SOURCES:
        return f"| {agent} | {have} | no source | | |", True
    kind, name = SOURCES[agent]
    where = name if kind == "script" else f"{kind} `{name}`"
    try:
        newest, versions, full = releases(kind, read(agent, kind, name, folder))
        return f"| {agent} | {have} | {newest} | {behind(have, newest, versions, full)} | {where} |", True
    # The last three: a document with another form, for example a list or null.
    except (OSError, ValueError, KeyError, TypeError, AttributeError, IndexError) as err:
        print(f"version-drift: {agent}: {type(err).__name__}: {err}", file=sys.stderr)
        return f"| {agent} | {have} | failed | | {where} |", False


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent)
    parser.add_argument("--from", dest="folder", type=Path)
    parser.add_argument("agents", nargs="*", metavar="AGENT")
    args = parser.parse_args()
    known = sorted(p.name for p in (args.root / "corpus").iterdir() if p.is_dir())
    unknown = sorted(set(args.agents) - set(known))
    if unknown:
        parser.error(f"not in corpus/: {', '.join(unknown)}")
    with ThreadPoolExecutor(8) as pool:
        rows = list(pool.map(lambda a: row(a, args.root, args.folder), args.agents or known))
    print("| Agent | Newest in corpus | Newest release | Releases behind | Source |")
    print("|---|---|---|---|---|")
    for text, _ in rows:
        print(text)
    return 0 if all(ok for _, ok in rows) else 1


if __name__ == "__main__":
    sys.exit(main())
