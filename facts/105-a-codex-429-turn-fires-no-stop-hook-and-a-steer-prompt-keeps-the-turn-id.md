# 105. A Codex 429 turn fires no Stop hook, and a steer prompt keeps the turn ID

## Measured

2026-12-16 (UTC), Codex CLI 0.177.1, on Linux (Debian 13, x64). The TUI
ran in a private tmux server (120 x 40) with a throwaway `HOME` and a
throwaway work folder. The model provider was the fake provider of the
kit. There was no ChatGPT login. The fake model of the kit
(`probes/agent/fake-model.py`) answered on the loopback address. The
answers came from the fake model, not from the real service.
Measured on: real machine.

## Method

1. `tools/make-limit-fixtures.py` ran the cases `codex` and `codex-steer`.
   Their files are in `fixtures/usage-limit/1/codex/` and
   `fixtures/usage-limit/1/codex-steer/`.
2. The script wrote `$HOME/.codex/hooks.json` before Codex started, with
   two command hooks: `UserPromptSubmit` and `Stop`. Each hook ran one
   recorder script. The recorder wrote the payload of stdin as one JSON
   line. The script trusted the hooks in the hooks review of Codex.
3. The fake model got the trigger `Fail with 429` and sent the
   `usage_limit_reached` answer of fact 098: HTTP 429, the
   `usage_limit_reached` body, `retry-after: 3600` and the `x-codex-*`
   headers.
4. Case `codex`: the script typed the prompt `Fail with 429 please.` in
   the idle TUI.
5. Case `codex-steer`: the script typed the prompt `Count from 1 to
   1000.`. The fake model sends no reply to this prompt, so the turn
   stays busy. The script waited for the busy screen, then 2 s more. Then
   it typed `Fail with 429 please.` during the held turn.
6. In each case, the script waited until the screen showed the limit
   line, then until the screen did not change for 5 s, then 5 s more.
   Then it read the screen, the hook lines and the rollout
   `$HOME/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl`.
7. The script kept the `event_msg` and `turn_context` records of the
   rollout, the user prompts and a short `session_meta`. It removed the
   other records. It replaced the home folder, the work folder and each
   UUID as the fixture README says.

## What was measured

1. Case `codex`: one hook fired, `UserPromptSubmit`. `Stop` did not fire.
   The payload had these keys: `session_id`, `turn_id`,
   `transcript_path`, `cwd`, `hook_event_name`, `model`,
   `permission_mode` (`"default"`) and `prompt`.
2. `session_id` was the `id` of the rollout `session_meta`. `turn_id` was
   the `turn_id` of the rollout turn. `transcript_path` named the rollout
   file.
3. The rollout of case `codex` had these `event_msg` records for the
   turn, in this order: `task_started`, `thread_settings_applied`,
   `item_completed` (the user message), `token_count` and
   `task_complete`. All had the same `turn_id`, where the record has one.
   The kept records had no `event_msg` with `payload.type: "error"`.
4. The `token_count` record had `info: null` and `rate_limits` with
   `limit_id: "codex"`, `primary: {used_percent: 100.0, window_minutes:
   300, resets_at: <epoch>}` and `secondary: {used_percent: 50.0,
   window_minutes: 10080, resets_at: <epoch>}`.
5. The `task_complete` record had `last_agent_message: null` and
   `error: {message: <the text of the screen line>, codex_error_info:
   "usage_limit_exceeded"}`. The turn took 112 ms (`duration_ms`).
6. Case `codex-steer`: two `UserPromptSubmit` hooks fired, one for each
   prompt. `Stop` did not fire. The two payloads had the same `turn_id`
   and the same `transcript_path`. The second prompt did not start a new
   turn.
7. The rollout of case `codex-steer` had one turn and one `task_started`.
   Each user message had the `turn_id` of the held turn. The second
   message had `user_input_order: 1`. The first `token_count` came before
   the second prompt, with `primary: null` and `secondary: null`. After
   the second prompt came a `token_count` with `primary.used_percent:
   100.0`, then `task_complete` with `codex_error_info:
   "usage_limit_exceeded"`. The `started_at` of `task_complete` was the
   start of the held turn, and `duration_ms` was 2951.
8. In each case, the screen showed `■ You’ve hit your usage limit.` and
   the idle input box `› Ask Codex to do anything`.

## Use

- A hook tool cannot find the end of a 429 turn with `Stop`. The rollout
  has the end: `task_complete` with `codex_error_info:
  "usage_limit_exceeded"`.
- The `transcript_path` of `UserPromptSubmit` names the rollout file. A
  tool can read the end of the turn there.
- A prompt during a held turn fires `UserPromptSubmit` with the `turn_id`
  of the held turn. A tool that counts one turn for each
  `UserPromptSubmit` counts too many turns.

## Comparison with fact 098

Fact 098 measured the same version with the same 429 answer. It read the
screen and the rollout, not the hooks. The rollout records of items 3 to
5 agree with fact 098. Fact 098 did not measure a prompt during a held
turn.

## Mechanism

Not known. The source code was not read.

## Incident

None.

## Screens

No corpus screen pins this fact. These fixture files hold the data:

- `fixtures/usage-limit/1/codex/hooks.jsonl`
- `fixtures/usage-limit/1/codex/rollout.jsonl`
- `fixtures/usage-limit/1/codex/screen.txt`
- `fixtures/usage-limit/1/codex-steer/hooks.jsonl`
- `fixtures/usage-limit/1/codex-steer/rollout.jsonl`
- `fixtures/usage-limit/1/codex-steer/screen.txt`

The cases `codex-user-prompt-submit`, `codex-rollout-limit`,
`codex-screen`, `codex-steer-same-turn`, `codex-steer-rollout-limit` and
`codex-steer-screen` of `fixtures/usage-limit/1/cases.json` check these
files.

## Not measured

- The real service. A real account at its limit was not measured, so the
  real hooks and records can differ.
- A ChatGPT login.
- Other hook events. Only `UserPromptSubmit` and `Stop` were registered.
- A Stop hook after a later turn that ends with no error.
- `codex exec`.
- Retries. This fact did not count the 429 requests. Fact 098 gives the
  retry count for the same answer.
- The rollout records that the script removed.
- A prompt during a held turn when the held turn ends with no error.
- macOS and Windows, and other versions of Codex.
