# 103. agy 1.5.25 fires no end hook after Escape or a deny

## Measured

2026-12-11 (UTC), agy 1.5.25, on Linux (Debian 13, x64, kernel 6.12).
The agy hook contract tests of the tg-bridge project measured it, not the
kit of this repository: `tests/contract/test_agy_hooks_contract.py`. The
conditions, the hooks file and the recorder are the same as in fact 101:
the fake model `agent-signals-fake-model` from the agent-signals tag
`go/v0.20.0`, a new agy home with no agy settings file, a new work folder
that was not in a temp folder, and a private tmux server, tmux 3.5a.
Measured on: real machine.

The tests:

1. Escape on a dialog: the prompt
   `Create a file named agent-signals-test.txt with the shell.` The fake
   model answered with a `run_command` call, and agy showed
   `Run this command?`. The test sent Escape.
2. Deny: the same prompt and dialog. The test sent the digit of
   `4. No, cancel`.
3. Approve, the control: the same prompt and dialog. The test sent `1`.
4. Escape on a held turn: the prompt `Count from 1 to 25.` The fake model
   holds this answer, so the turn stays busy. The test sent Escape at the
   first busy screen (wait 0 s), or 3 s after it (wait 3 s). Each wait was
   one test run.

After the screen read idle, each test waited 2 s and copied the records.
Then it waited 5 s more and asserted that no new record came.

## What was measured

1. The records of each test:

   | Test | Records | After the answer |
   |---|---|---|
   | Escape on the dialog | `SessionStart`, `PreInvocation`, `PreToolUse` | none |
   | `4. No, cancel` on the dialog | `SessionStart`, `PreInvocation`, `PreToolUse` | none |
   | `1` on the dialog | `SessionStart`, `PreInvocation`, `PreToolUse` | `PostToolUse`, `PostInvocation`, `PreInvocation`, `PostInvocation`, `Stop` |
   | Escape on a held turn, wait 0 s | `SessionStart`, `PreInvocation` | none |
   | Escape on a held turn, wait 3 s | `SessionStart`, `PreInvocation` | none |

2. After Escape or a deny, no `PostToolUse`, no `PostInvocation` and no
   `Stop` came within 7 s after the idle screen. No `Stop` came with a
   `terminationReason` for a cancel.
3. The records of Escape and of the deny on the dialog had the same events
   and the same keys. The values of the keys were not compared. So the
   event names and the keys do not tell these two cases apart.
4. `PreToolUse` came before the test saw the dialog, about 0.05 s after
   `PreInvocation`.
5. After the approve, `Stop` had `terminationReason` `NO_TOOL_CALL` (fact
   101, item 5).
6. With Escape at the first busy screen, `PreInvocation` was already in
   the records. The test of wait 0 s did not need it. The tg-bridge notes
   say that with no wait only `SessionStart` came. The records of this run
   do not show that.

## Comparison with other facts

- Fact 41 (agy 1.4.7): a deny and Escape on the file dialog
  (`Allow creation of this file?`) fired no `PostToolUse`, no
  `PostInvocation` and no `Stop`. Items 1 and 2 agree for agy 1.5.25 and
  the command dialog. Fact 41 did not measure a deny of a command dialog.
- Fact 28 (agy 1.4.7): Escape on a dialog gave no hook. Item 1 agrees.
- Fact 42, item 5 (agy 1.4.7): `1` on a write dialog gave `PostToolUse`
  after the answer, then `PostInvocation`, `PreInvocation`,
  `PostInvocation` and `Stop`. The approve of item 1 agrees.
- The earlier agy facts did not measure Escape on a held turn with no
  dialog. Item 1 shows the same rule there: no end hook.
- Fact 100: the screen after each Escape shows
  `Interrupted · What should Antigravity CLI do instead?` and reads idle.

## Mechanism

Not measured. A possible cause: agy ends a turn after Escape or a deny
without its normal end path, so it calls neither `PostInvocation` nor
`Stop`. The tests saw only the missing records. They did not read the
code of agy. Fact 41 gives the same possible cause.

## Use

No `Stop` came within 7 s after the idle screen. A longer wait was not
measured. A reader must not wait for `Stop` after Escape or a deny. It
must take the end of such a turn from the screen. Fact 45 measured the
end of a turn in the summaries database on agy 1.4.7 only. This fact did
not measure the database on agy 1.5.25. After `PreToolUse` with no `PostToolUse`, the hooks do
not tell a running tool, a waiting dialog and a cancelled call apart.

## Incident

None.

## Screens

No corpus screen of this commit pins this fact. Fact 100 gives the
screens after Escape on the dialog and on a held turn.

## Not measured

- A real model. A real model can end a turn with a tool loop, a limit or
  an error, with other hook values.
- Ctrl-C, and "No" with a text from the operator.
- A deny or Escape on the file dialog in agy 1.5.25.
- A wait of more than 7 s after the idle screen.
- The transcript and the summaries database after these turns.
- More than one run of each test in the records of this fact.
- macOS and Windows. The CPU model was not recorded. Other agy versions.
