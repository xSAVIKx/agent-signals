# 100. agy 1.5.25 with always-proceed ignores an ask rule

## Measured

2026-12-11 (UTC), agy 1.5.25 (`agy --version`), on Linux (Debian 13,
x64, kernel 6.12). The agy
contract tests of the tg-bridge project measured it, not the kit of this
repository: `tests/contract/test_agy_contract.py` (5 tests) and
`tests/contract/test_agy_writes_contract.py` (7 tests). All 12 tests
passed, and 0 failed. Measured on: real machine.

Conditions:

- The fake model `agent-signals-fake-model`, built from the agent-signals
  tag `go/v0.20.0` on 2026-12-11. No real model and no login.
- Each test made a new agy home and a new work folder. No test used a
  real home. The work folder was below `~/.cache`, not in a temp folder:
  the tests refuse a work folder in a temp folder.
- Each test ran agy in a private tmux server, tmux 3.5a, in a pane of 80
  columns and 24 rows.
- Each test ran one time.

## What was measured

Each test asserted a screen state with the agy reader of tg-bridge. It
saved the text of the screen that it asserted. The screens below come from
these files.

1. A new work folder showed the trust question
   `Do you trust the contents of this project?`. The mark was on
   `Yes, I trust this folder`.
2. In a new home with no agy settings file and no option, a shell command
   (`touch agent-signals-test.txt`) showed the dialog `Run this command?`
   with these options:
   - `1. Yes, run command`
   - `2. Yes, and always allow in this conversation for commands that start with 'touch'`
   - `3. Yes, and always allow for commands that start with 'touch' (Persist to settings.json)`
   - `4. No, cancel`

   At 80 columns, options 2 and 3 wrap to a second line. The dialog has no
   frame.
3. With the file `<home>/.gemini/antigravity-cli/settings.json` that sets
   `toolPermission` to `always-proceed`, the same shell command ran with no
   dialog. The control test fails when the setting is not there.
4. With no agy settings file and the option
   `--settings '{"permissions":{"ask":["write_file(*)"]}}'`, a write of
   `agent-signals-write.txt` in the work folder showed the dialog
   `Allow creation of this file?`. The first option was
   `1. Yes, allow creation`, and the second option was
   `2. No, deny creation`.
5. With `toolPermission` `always-proceed` in the settings file of the
   home and the same `--settings` option, agy wrote the file in the work
   folder with no dialog. The test saw no PERMISSION screen. The pane
   ended idle with `Edited 1 file (agent-signals-write.txt)`. So the ask
   rule did not make agy ask under always-proceed.
6. Escape on the command dialog of item 2 gave the line
   `Interrupted · What should Antigravity CLI do instead?`, a framed empty
   box and `? for shortcuts`. The test found no file
   `agent-signals-test.txt` after the Escape.
7. Escape on a held turn (`Count from 1 to 25.`, footer `esc to cancel`)
   gave the same `Interrupted` line, a framed empty box and
   `? for shortcuts`.
8. A plain agy pane logs the line
   `[RemoteControl] Session toggle is off, staying disconnected`. The test
   `test_a_plain_pane_logs_that_remote_control_is_off` asserts this line.

## Comparison with other facts

- Fact 85 (agy 1.5.1, the kit, the fake model): a new home with no agy
  settings file and the same `--settings` ask rule showed the write dialog
  in the work folder, outside a temp folder. Item 4 agrees. The dialog
  text and the two options are the same as in fact 85.
- Fact 85 did not measure a home with a known settings file. Item 5 is
  new: under `toolPermission` `always-proceed`, the ask rule of
  `--settings` has no effect on a write in the work folder.
- Fact 85 reports a tg-bridge measurement with a real home and no option:
  a write in the work folder showed no dialog. A home with
  `toolPermission` `always-proceed` gives the same result. This fact did
  not test whether that home had this setting.
- Fact 77 (agy 1.5.1) and the screen `permission-v1-5-8` (agy 1.5.8): the
  same fake model answer gave the same command dialog with the same four
  options. Item 2 agrees for agy 1.5.25.
- Fact 10 and fact 17: the trust menu starts on the accept option. Item 1
  agrees.
- Fact 41 (agy 1.4.7): Escape on a dialog shows
  `Interrupted · What should Antigravity CLI do instead?`. Items 6 and 7
  agree.

## Mechanism

Not known. The setting `toolPermission` `always-proceed` seems to come
before the `permissions.ask` rules of `--settings`. This project did not
read the agy source code or its documentation for this order.

## Incident

None.

## Screens

The tg-bridge tests saved 8 screens. Each screen is in `corpus/agy/screens/`
with the work folder replaced with `/work/example`:

| Screen | State | Item |
|---|---|---|
| `trust-new-folder-linux-v1-5-25` | TRUST | 1 |
| `idle-start-linux-v1-5-25` | IDLE | - |
| `busy-turn-linux-v1-5-25` | BUSY | 7 |
| `permission-command-linux-v1-5-25` | PERMISSION | 2 |
| `idle-escape-dialog-linux-v1-5-25` | IDLE | 6 |
| `idle-escape-busy-linux-v1-5-25` | IDLE | 7 |
| `permission-write-linux-v1-5-25` | PERMISSION | 4 |
| `idle-ask-always-proceed-linux-v1-5-25` | IDLE | 5 |

## Not measured

- The payload of the status line.
- The usage limit and login texts. The fake model of `go/v0.20.0` has no
  agy 429 answer.
- A real home and a real login.
- A real model.
- macOS and Windows. The CPU model was not recorded.
- Other values of `toolPermission`, an ask rule in the settings file of
  the home, and a write outside the work folder under always-proceed.
- A shell command with the ask rule under always-proceed.
- The agy hooks. A later batch of the tg-bridge tests will measure them.
- More than one run of each test, and other versions of agy.
