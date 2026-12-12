# Fixtures for handoff-note/1

These files test the reader and the writer of a handoff note. Section 2
of `docs/specs/handoff-and-operator-tools-v1.md` gives the format. Section
6 of the spec asks for these fixtures.

`cases.json` lists each case and the expected result:

| Case | Input | Expected result |
|---|---|---|
| `valid` | `valid.md` | A reader accepts the note. |
| `too-large` | `too-large.md` | A reader refuses the note. The note has more than 32 KiB, and the summary has more than 4,000 characters. |
| `symbolic-link-folder` | `make-symlink-case.sh folder` | A reader and a writer refuse the path. The folder `.<tool>` is a symbolic link. |
| `symbolic-link-note` | `make-symlink-case.sh note` | A reader and a writer refuse the path. The note file is a symbolic link. |

Git cannot keep a symbolic link the same way on each OS. So a script
makes the two cases with a symbolic link:

1. Make an empty temporary folder.
2. Run `sh make-symlink-case.sh KIND DIR TOOL`. KIND is `folder` or
   `note`. TOOL is `aw` or `tg-bridge`.
3. Use the note path that the script prints.
4. Delete the temporary folder.

`tools/internal/validate` checks that `valid.md` obeys each cap and
each field rule of the spec, and that `too-large.md` breaks the caps.
`tools/test-handoff-fixtures.sh` tests the script.
