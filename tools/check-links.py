#!/usr/bin/env python3
"""Check the relative links of the tracked Markdown files.

Each relative link in a tracked *.md file must point to a tracked file or
to a folder that holds a tracked file. The script does not check the
'#anchor' part of a link. It skips links with a scheme (http, https,
mailto and others), links that are only an anchor, and the text in code
blocks and in inline code.

The script does not read the data copies (go/data/,
python/src/agent_signals/data/) or CHANGELOG.md. release-please writes
CHANGELOG.md, and the sync scripts write the data copies.

Run: python3 -I tools/check-links.py [--root DIR]
Exit status: 0 when each link resolves, 1 when a link is broken.
"""

import argparse
import posixpath
import re
import subprocess
import sys
from urllib.parse import unquote

SKIP_PREFIXES = ("go/data/", "python/src/agent_signals/data/")
SKIP_FILES = {"CHANGELOG.md"}

FENCE = re.compile(r"^ {0,3}(`{3,}|~{3,})")
INLINE_CODE = re.compile(r"(`+)(?:(?!\1).)+?\1")
# [text](target) and ![alt](target). The text can hold one level of [].
INLINE_LINK = re.compile(r"!?\[(?:[^\[\]]|\[[^\[\]]*\])*\]\(\s*(<[^>]*>|[^\s()]*(?:\([^\s()]*\)[^\s()]*)*)")
# [label]: target
REF_DEF = re.compile(r"^ {0,3}\[[^\]]+\]:\s*(<[^>]*>|\S+)")
SCHEME = re.compile(r"^[A-Za-z][A-Za-z0-9+.-]*:")


def git_files(root):
    out = subprocess.run(
        ["git", "-C", root, "ls-files", "-z"],
        check=True,
        capture_output=True,
    ).stdout
    return [p for p in out.decode("utf-8").split("\0") if p]


def links(text):
    """Yield (line number, target) for each link outside code."""
    fence = None
    for n, line in enumerate(text.splitlines(), 1):
        m = FENCE.match(line)
        if fence:
            if m and m.group(1)[0] == fence[0] and len(m.group(1)) >= len(fence):
                fence = None
            continue
        if m:
            fence = m.group(1)
            continue
        line = INLINE_CODE.sub("", line)
        for m in INLINE_LINK.finditer(line):
            yield n, m.group(1)
        m = REF_DEF.match(line)
        if m:
            yield n, m.group(1)


def check(root):
    files = git_files(root)
    tracked = set(files)
    folders = set()
    for f in files:
        d = posixpath.dirname(f)
        while d:
            folders.add(d)
            d = posixpath.dirname(d)
    checked = 0
    broken = []
    for f in sorted(files):
        if not f.endswith(".md") or f in SKIP_FILES or f.startswith(SKIP_PREFIXES):
            continue
        with open(posixpath.join(root, f), encoding="utf-8") as fh:
            text = fh.read()
        for n, target in links(text):
            if target.startswith("<") and target.endswith(">"):
                target = target[1:-1]
            if not target or target.startswith("#") or SCHEME.match(target):
                continue
            path = unquote(target.split("#", 1)[0].split("?", 1)[0])
            if not path:
                continue
            checked += 1
            if path.startswith("/"):
                full = posixpath.normpath(path.lstrip("/"))
            else:
                full = posixpath.normpath(posixpath.join(posixpath.dirname(f), path))
            if full == "." or full in tracked or full.rstrip("/") in folders:
                continue
            broken.append((f, n, target))
    return checked, broken


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--root", default=".", help="the repository folder")
    args = ap.parse_args()
    checked, broken = check(args.root)
    for f, n, target in broken:
        print(f"{f}:{n}: broken link: {target}")
    print(f"checked {checked} relative links, {len(broken)} broken")
    return 1 if broken else 0


if __name__ == "__main__":
    sys.exit(main())
