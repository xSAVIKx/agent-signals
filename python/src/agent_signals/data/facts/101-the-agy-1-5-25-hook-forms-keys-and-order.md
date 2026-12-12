# 101. The agy 1.5.25 hook forms, keys and order

## Measured

2026-12-11 (UTC), agy 1.5.25, on Linux (Debian 13, x64, kernel 6.12).
The agy hook contract tests of the tg-bridge project measured it, not the
kit of this repository: `tests/contract/test_agy_hooks_contract.py`. A
recorder script ran for each hook call. It wrote one JSON line with the
payload, the time, a form label (`flat` or `group`) and the value of
`ANTIGRAVITY_CONVERSATION_ID` in its environment. It printed `{}` for
`Stop` and nothing for the other events. Measured on: real machine.

Conditions:

- The fake model `agent-signals-fake-model`, built from the agent-signals
  tag `go/v0.20.0`. No real model and no login.
- Each test made a new agy home and a new work folder. The work folder was
  not in a temp folder. The home had no agy settings file.
- Each test ran agy in a private tmux server, tmux 3.5a.
- The test wrote `<home>/.gemini/config/hooks.json` before agy started,
  with two named hooks:

  ```json
  {"probe-flat": {"<event>": [{"type": "command", "command": "<recorder> flat", "timeout": 10}]},
   "probe-group": {"PreToolUse": [{"matcher": "*", "hooks": [{"type": "command", "command": "<recorder> group", "timeout": 10}]}],
                   "PostToolUse": [{"matcher": "*", "hooks": [{"type": "command", "command": "<recorder> group", "timeout": 10}]}]}}
  ```

  `probe-flat` had a flat list for each of the six events:
  `SessionStart`, `PreInvocation`, `PostInvocation`, `PreToolUse`,
  `PostToolUse` and `Stop`.
- The tg-bridge notes say that each hook test ran 5 times with no failure.
  This fact has the records of one run.

## What was measured

1. With the file above, `SessionStart`, `PreInvocation`, `PostInvocation`
   and `Stop` came only from the flat list. `PreToolUse` and
   `PostToolUse` came only from the grouped list. The flat list of the two
   tool events gave no record, and it did not make agy refuse the file.
   This is true for each of the 34 records of the 7 test runs.
2. A second test put a grouped list (`matcher` and `hooks`) under `Stop`
   in `probe-group`. The test found no record after a full turn: the valid
   flat hooks of `probe-flat` did not fire either. The agy log had the line
   `Failed to parse hooks file` and the text
   `Stop[0]: command hook must specify 'command'`. The test asserted these
   two texts. The tg-bridge notes say that agy also logged
   `loaded 2 named hooks from 1 hooks.json file(s)` at the start, and that
   the parse error came at the first prompt. They say that a first run gave
   the same error for a grouped list under `SessionStart`,
   `PreInvocation` and `PostInvocation`. This fact has no record or log of
   these items.
3. Each record has `hookEventName`, with the name of one of the six
   events. The keys of each record:

   | Event | Keys |
   |---|---|
   | all six | `artifactDirectoryPath`, `conversationId`, `cwd`, `hookEventName`, `lastUserInput`, `modelName`, `rootConversationId`, `transcriptPath`, `workspacePaths` |
   | `PreInvocation`, `PostInvocation` | the keys of all six, and `initialNumSteps`, `invocationNum` |
   | `PreToolUse` | the keys of all six, and `stepIdx`, `toolCall` |
   | `PostToolUse` | the keys of all six, and `stepIdx`, `toolCall`, `result`, `error` |
   | `Stop` | the keys of all six, and `continuationActive`, `error`, `executionNum`, `fullyIdle`, `terminationReason` |

   The test asserted these exact sets.
4. Values in the records:
   - `cwd` is the work folder, and `workspacePaths` is a list with only
     the work folder.
   - `artifactDirectoryPath` is
     `<home>/.gemini/antigravity-cli/brain/<conversation id>`.
   - `transcriptPath` is
     `<home>/.gemini/antigravity-cli/brain/<conversation id>/.system_generated/logs/transcript_full.jsonl`.
   - `modelName` is the model name of the fake model.
   - `toolCall` has the keys `id`, `name` and `args`. For the shell
     command, `name` was `run_command`, `id` was the tool call ID that the
     fake model sent, and the `args` keys were `CommandLine`,
     `WaitMsBeforeAsync` and `toolSummary`.
   - `PostToolUse` of a command that ran had `error` empty and `result`
     `Command exited with code 0.` followed by `No output from the
     command.`
   - `Stop` had `terminationReason` `NO_TOOL_CALL`, `fullyIdle` `true`,
     `continuationActive` `false`, `executionNum` 0 and `error` empty.
5. The order of the hooks. The time is from the recorder, from the first
   record of the turn:

   | Turn | Hooks |
   |---|---|
   | A plain answer, first prompt | `SessionStart` (0 s), `PreInvocation` (0.03 s), `PostInvocation` (0.08 s), `Stop` (0.11 s) |
   | A shell command, `1` on `Run this command?` | `SessionStart` (0 s), `PreInvocation` (0.02 s, `invocationNum` 0), `PreToolUse` (0.06 s), `PostToolUse` (0.15 s), `PostInvocation` (0.18 s, `invocationNum` 0), `PreInvocation` (0.21 s, `invocationNum` 1), `PostInvocation` (0.24 s, `invocationNum` 1), `Stop` (0.27 s) |

   `initialNumSteps` was 1 for invocation 0 and 3 for invocation 1.
   `PreToolUse` came before the test saw the dialog. The test sent `1`
   when it saw the dialog.
6. `SessionStart` came at the first prompt, not at the start of agy. Its
   `lastUserInput` holds that first prompt.
7. `PreInvocation` has the prompt under `lastUserInput`. It has no
   `prompt` key. For a typed prompt of 54 characters
   (`Say hello. marker-<uuid>`), the test asserted that `lastUserInput` is
   equal to the typed text. Each event of a turn has the same
   `lastUserInput`. A new prompt changes it (fact 102).

## Comparison with other facts

- Fact 28 and fact 42 (agy 1.4.7): agy read hooks from
  `~/.gemini/config/hooks.json`, and the six event names were the same.
  Item 1 agrees.
- Fact 42 (agy 1.4.7): `PreToolUse` and `PostToolUse` fired only in a
  group with a `matcher`. In fact 28, the flat form did not fire for these
  two events. Item 1 agrees for agy 1.5.25. Fact 42 did not measure a
  grouped list for the other four events. Item 2 is new.
- Fact 42 gave the keys of `PreToolUse` with no `cwd`, no
  `hookEventName` and no `rootConversationId`. Fact 28 gave the same
  common keys with no such three keys. In agy 1.5.25, each record has
  these three keys.
- Fact 42: `toolCall` had `name` and `args`, and `PostToolUse` added only
  `error`. In agy 1.5.25, `toolCall` also has `id`, and `PostToolUse` also
  has `result`.
- Fact 28: `Stop` added `executionNum`, `fullyIdle`, `terminationReason`
  and `error`. In agy 1.5.25, `Stop` also has `continuationActive`.
- Fact 42, item 5: the order of a write with `1` on the dialog starts
  with `PreInvocation`. The order of item 5 for a shell command starts
  with `SessionStart`, because it was the first prompt. After
  `SessionStart`, the two orders are the same.
- Fact 42, item 7: `Stop` had `terminationReason` `NO_TOOL_CALL` and
  `fullyIdle` `true`. Item 4 agrees.
- Fact 28 named `transcript.jsonl` as the transcript. Facts 45 and 89
  found `transcript.jsonl` and `transcript_full.jsonl` in the same folder.
  The `transcriptPath` of agy 1.5.25 names `transcript_full.jsonl`. The
  earlier facts did not record the value of `transcriptPath`.

## Mechanism

Not known for item 2. agy seems to parse the hooks file as one unit. One
handler with no `command` key makes the parse fail, and then agy uses no
hook of the file. A flat list under a tool event is a valid list that agy
does not use for that event, so it does not make the parse fail.

The recorder gave the same command for each event. So the records cannot
prove which event called the hook. `hookEventName`, the form label, the key
set and the order agree in each record.

## Use

- A tool that writes agy hooks must write a flat list for
  `SessionStart`, `PreInvocation`, `PostInvocation` and `Stop`, and a
  `matcher` group for `PreToolUse` and `PostToolUse`. Two wrong forms
  have different results:
  - A grouped handler under `Stop` (item 2) made the parse fail. Then no
    hook of the file fired, also the hooks of other tools in the same
    file.
  - A flat list under `PreToolUse` or `PostToolUse` (item 1) gave no
    error. agy ignored that list, and the other hooks fired. A tool
    cannot find this form in the agy log.
- After it writes the file, such a tool can read the agy log for
  `Failed to parse hooks file` at the first prompt.
- A reader can take the event from `hookEventName` and the prompt from
  `lastUserInput`.

## Incident

None.

## Screens

No corpus screen pins this fact.

## Not measured

- A real model, a real home and a real login. A real model can end a turn
  with a tool loop, a limit or an error, with other values of
  `terminationReason` and `error`.
- A prompt of more than 800 characters (`[Pasted text #N]`), a prompt with
  a trailing space, and a prompt with a newline. `lastUserInput` can differ
  from the typed text there.
- A hook that prints a `decision`, a matcher other than `*`, and other
  tools than `run_command`.
- Whether `transcript_full.jsonl` exists at the time of the hook.
- The agy log lines of item 2, other than the two texts that the test
  asserted.
- Two hooks files, and `.agents/hooks.json` in the work folder.
- macOS and Windows. The CPU model was not recorded. Other agy versions.
