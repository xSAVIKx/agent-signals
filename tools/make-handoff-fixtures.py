"""Makes the generated notes of fixtures/handoff-note/1/ from valid.md.

Run: python3 -I tools/make-handoff-fixtures.py

too-large.md: each section is within its cap in characters (Unicode code
points), but the note has more than 32 KiB, because each character of the
summary and the turns has 4 bytes in UTF-8.

summary-too-long.md: the note has less than 32 KiB, but the summary has
4,001 characters.
"""

import pathlib
import re

DIR = pathlib.Path(__file__).resolve().parent.parent / "fixtures" / "handoff-note" / "1"
WIDE = "\U0001D538"  # MATHEMATICAL DOUBLE-STRUCK CAPITAL A: 4 bytes in UTF-8.
RULES = "# Rules for the target session\n"


def wrap(text, width=70):
    return "\n".join(text[i:i + width] for i in range(0, len(text), width)) + "\n"


def note(handoff_id, summary, turns):
    valid = (DIR / "valid.md").read_text(encoding="utf-8")
    head = valid.split("# Summary from the source agent\n", 1)[0]
    head = re.sub(r"(?m)^handoff_id: .*$", "handoff_id: " + handoff_id, head)
    rules = valid[valid.index(RULES):]
    parts = [head, "# Summary from the source agent\n\n", summary, "\n# Recent turns\n\n"]
    for who, text in turns:
        parts += ["## ", who, "\n", text, "\n"]
    parts.append(rules)
    return "".join(parts)


def write(name, text):
    (DIR / name).write_bytes(text.encode("utf-8"))


# Line breaks count as characters, so keep the text below each cap.
wide_summary = wrap(WIDE * 3900)
wide_turns = [("Operator" if i % 2 == 0 else "claude", wrap(WIDE * 980)) for i in range(6)]
write("too-large.md", note("7f1c2a9e-0000-4000-8000-000000000002", wide_summary, wide_turns))

long_summary = wrap("x" * 4001, width=4001)
write("summary-too-long.md", note("7f1c2a9e-0000-4000-8000-000000000004", long_summary,
                                  [("Operator", "Write the test for an empty settings file.\n")]))
