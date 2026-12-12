# Fixtures for handoff-note/1

These files test the reader and the writer of a handoff note. Section 2
of `docs/specs/handoff-and-operator-tools-v1.md` gives the format. Section
6 of the spec asks for these fixtures.

`cases.json` lists each case and the expected result:

| Case | Input | Expected result |
|---|---|---|
| `valid` | `valid.md` | A reader accepts the note. |
| `too-large` | `too-large.md` | A reader refuses the note. The note has more than 32 KiB. Each section is within its cap in characters. |
| `summary-too-long` | `summary-too-long.md` | A reader refuses the note. The summary has 4,001 characters. The note has less than 32 KiB. |
| `symbolic-link-folder` | `make-symlink-case.sh folder` | A reader and a writer refuse the path. The folder `.<tool>` is a symbolic link. |
| `symbolic-link-note` | `make-symlink-case.sh note` | A reader and a writer refuse the path. The note file is a symbolic link. |

## Characters

These fixtures count a character as one Unicode code point. In
`too-large.md`, each character of the summary and of the turns has 4
bytes in UTF-8 and 2 units in UTF-16. A tool that counts UTF-16 units
finds a summary over its cap and also refuses the note, but for a
different reason.

## The cases with a symbolic link

Git cannot keep a symbolic link the same way on each OS. So a script
makes the two cases with a symbolic link:

1. Make an empty temporary folder.
2. Run `sh make-symlink-case.sh KIND DIR TOOL`. KIND is `folder` or
   `note`. TOOL is `aw` or `tg-bridge`.
3. Use the note path that the script prints. The path has no other
   symbolic link.
4. Delete the temporary folder.

## Checks

- `tools/internal/validate` checks each note against the caps, the
  front matter fields and the sections of the spec.
- `tools/make-handoff-fixtures.py` makes `too-large.md` and
  `summary-too-long.md` from `valid.md`.
- `tools/test-handoff-fixtures.sh` tests the script and checks that the
  generated notes are up to date.
