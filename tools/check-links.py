#!/usr/bin/env python3
"""Check the relative links of the tracked Markdown files.

Each relative link in a tracked *.md file must point to a tracked file or
to a folder that holds a tracked file. The script does not check the
'#anchor' part of a link. It skips links with a scheme (http, https,
mailto and others), links that are only an anchor, and the text in code
blocks and in inline code. It reads a link in the text of a link, for
example [![alt](img.png)](page.md), and link text across lines.

Limits: inline code that continues on the next line is not masked, and
the script does not read HTML links.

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

# A fence line is optional white space, then ``` or ~~~. The script accepts
# any indentation, so that a fence in a list item is found too.
FENCE = re.compile(r"^[ \t]*(`{3,}|~{3,})(.*)$")
INLINE_CODE = re.compile(r"(`+)(?:(?!\1).)+?\1")
# Link text: a character that is not a bracket, or one level of [].
# A line break is permitted, but a blank line is not.
_TEXT = r"(?:[^\[\]\n]|\n(?![ \t]*\n)|\[[^\[\]]*\])*"
# A target character: a backslash escape, or not white space and not ().
_CHAR = r"(?:\\.|[^\s()\\])"
# [text](target) and ![alt](target). The target can hold one level of ().
INLINE_LINK = re.compile(
    r"!?\[(?P<text>" + _TEXT + r")\]\(\s*"
    r"(?P<target><[^>\n]*>|" + _CHAR + r"*(?:\(" + _CHAR + r"*\)" + _CHAR + r"*)*)"
)
# [label]: target
REF_DEF = re.compile(r"^ {0,3}\[[^\]\n]+\]:[ \t]*(?P<target><[^>\n]*>|\S+)", re.M)
SCHEME = re.compile(r"^[A-Za-z][A-Za-z0-9+.-]*:")
# A CommonMark backslash escape: a backslash before ASCII punctuation.
ESCAPE = re.compile(r"\\([!-/:-@\[-`{-~])")


def git_files(root):
    out = subprocess.run(
        ["git", "-C", root, "ls-files", "-z"],
        check=True,
        capture_output=True,
    ).stdout
    return [p for p in out.decode("utf-8").split("\0") if p]


def mask(text):
    """Return the text with code blocks and inline code replaced by spaces.

    The result has the same length and the same line breaks as the text,
    so an offset in the result is also an offset in the text.
    """
    out = []
    fence = None
    for line in text.splitlines(keepends=True):
        body = line.rstrip("\r\n")
        end = line[len(body):]
        m = FENCE.match(body)
        if fence:
            if (
                m
                and m.group(1)[0] == fence[0]
                and len(m.group(1)) >= len(fence)
                and not m.group(2).strip()
            ):
                fence = None
            out.append(" " * len(body) + end)
            continue
        # A backtick fence cannot have a backtick in its info text. Such a
        # line is inline code, so the code below masks it.
        if m and not (m.group(1)[0] == "`" and "`" in m.group(2)):
            fence = m.group(1)
            out.append(" " * len(body) + end)
            continue
        out.append(INLINE_CODE.sub(lambda c: " " * len(c.group(0)), body) + end)
    return "".join(out)


def inline_links(text, base=0):
    """Yield (offset, target) for each inline link, also for a nested link."""
    for m in INLINE_LINK.finditer(text):
        yield base + m.start("target"), m.group("target")
        # The text of a link can hold an image: [![alt](img.png)](page.md).
        yield from inline_links(m.group("text"), base + m.start("text"))


def links(text):
    """Yield (line number, target) for each link outside code."""
    text = mask(text)
    found = list(inline_links(text))
    found += [(m.start("target"), m.group("target")) for m in REF_DEF.finditer(text)]
    for offset, target in sorted(found):
        yield text.count("\n", 0, offset) + 1, target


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
            target = ESCAPE.sub(r"\1", target)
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
