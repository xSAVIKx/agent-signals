# 110. Claude Code hooks get the model, and a Stop hook gets the reply of the current turn

## Measured

2026-12-18 (UTC), Claude Code 2.1.353, on Linux (Debian 13, x64). One
interactive session ran in a private tmux server (120 x 40) with the kit
command `kit session start NAME claude --via tmux --home fixture`: a
throwaway `HOME`, a throwaway `CLAUDE_CONFIG_DIR` and the fake model of
the kit (`probes/agent/fake-model.py`). No real model ran. The arguments
were `--permission-mode manual --settings JSON`. The JSON added a
`PreToolUse` hook (matcher `Bash`) and a `Stop` hook. Each hook appended
its input to one file. On 2026-12-19 (UTC), the same session ran again in
the same way (session 1 of `fixtures/claude-drift-2-1-353/README.md`).
Its scrubbed hook inputs are `fixtures/claude-drift-2-1-353/hooks.jsonl`,
and they agree with each item below.
Measured on: real machine.

## Method

1. Turn 1: the prompt `Reply with the word ok.`. The fake model replied
   with the text `The fixture has no more to say.`.
2. Turn 2: the prompt `Create a file named agent-signals-test.txt that
   holds the word hello.`. The fake model sent one `Bash` call
   (`touch agent-signals-test.txt`). The key `1` approved the dialog. Then
   the fake model replied with `The fixture finished the tool call.`.
3. The keys of each hook input were read, and the values of `model`,
   `context_window` and `last_assistant_message`.

## What was measured

1. The file got 3 inputs: `Stop` (turn 1), `PreToolUse` (turn 2) and
   `Stop` (turn 2).
2. Each input had the key `model` with the value `"claude-opus-5-5"`, and
   the key `context_window` with the value
   `{"context_window_size": 1000000}`.
3. The keys of `PreToolUse`: `context_window`, `cwd`, `effort`,
   `hook_event_name`, `model`, `permission_mode`, `prompt_id`,
   `session_id`, `tool_input`, `tool_name`, `tool_use_id`,
   `transcript_path`.
4. The keys of `Stop`: `background_tasks`, `context_window`, `cwd`,
   `effort`, `hook_event_name`, `last_assistant_message`, `model`,
   `permission_mode`, `prompt_id`, `session_crons`, `session_id`,
   `stop_hook_active`, `transcript_path`.
5. `last_assistant_message` of the `Stop` input of turn 1 was `The
   fixture has no more to say.`. In turn 2 it was `The fixture finished
   the tool call.`. Each value is the reply of its own turn.
6. Other values: `effort` was `{"level": "medium"}`, `background_tasks`
   and `session_crons` were `[]`, and `stop_hook_active` was `false`.
   `permission_mode` was `"default"` in each input, while the footer of
   the screen showed `⏸ manual mode on`.

## Mechanism

The release notes of 2.1.345 say: "Added `model` and
`context_window.context_window_size` to what tool, permission and Stop
hooks receive". The release notes of 2.1.339 say: "Fixed Stop hooks
receiving an earlier turn's reply in `last_assistant_message`". The
measurement agrees with both lines. The source code was not read.

The model name is the name that Claude Code sent to the fake model. The
fake model does not choose it.

## Incident

None. This fact measures the findings 46 and 47 of
`docs/release-drift.md`.

## Screens

No corpus screen. The record is
`fixtures/claude-drift-2-1-353/hooks.jsonl`: three lines, `Stop`,
`PreToolUse` and `Stop`, in the order of item 1. The README.md of that
folder tells which values were scrubbed.

## Not measured

- The `PermissionRequest` hook. The release note names permission hooks,
  but no `PermissionRequest` hook ran.
- `PostToolUse`, `UserPromptSubmit`, `Notification` and other hooks.
- A version before 2.1.339, so this fact does not show the old
  `last_assistant_message` value.
- A real model, a claude.ai login, another model or another context
  window size.
- A turn whose reply has more than one text block, or a turn that ends
  with an error or with Esc.
- macOS and Windows.
