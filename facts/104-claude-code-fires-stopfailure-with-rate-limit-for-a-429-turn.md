# 104. Claude Code fires StopFailure with rate_limit for a 429 turn

## Measured

2026-12-16 (UTC), Claude Code 2.1.347, on Linux (Debian 13, x64). The
interactive mode ran in a private tmux server (120 x 40) with a throwaway
`HOME`, a throwaway `CLAUDE_CONFIG_DIR`, a throwaway work folder and the
fake API key of the kit. There was no login. The header line showed
`API Usage Billing`. The fake model of the kit
(`probes/agent/fake-model.py`) answered on the loopback address. The
answers came from the fake model, not from the real API.
Measured on: real machine.

## Method

1. `tools/make-limit-fixtures.py` ran the case `claude`. Its files are in
   `fixtures/usage-limit/1/claude/`.
2. The script wrote four command hooks into
   `$CLAUDE_CONFIG_DIR/settings.json` before Claude Code started:
   `UserPromptSubmit`, `Stop`, `StopFailure` and `Notification`. Each hook
   ran one recorder script with a time-out of 10 s. The recorder wrote the
   payload of stdin as one JSON line.
3. The script typed the prompt `Fail with 429 please.`. The fake model got
   the trigger `Fail with 429` and sent the 429 answer of fact 097: HTTP
   429, the `rate_limit_error` body, `retry-after: 3600` and the unified
   headers.
4. The script waited until the screen showed `429`, then until the screen
   did not change for 5 s, then 5 s more. Then it read the screen and the
   hook lines.
5. The script replaced the home folder with `~`, the work folder with
   `/work/example`, and each UUID with a fixed UUID. Two fields with the
   same fixed UUID had the same value.

## What was measured

1. Two hooks fired, in this order: `UserPromptSubmit`, then `StopFailure`.
   `Stop` and `Notification` did not fire.
2. The `UserPromptSubmit` payload had these keys: `session_id`,
   `transcript_path`, `cwd`, `prompt_id`, `permission_mode`
   (`"default"`), `hook_event_name` and `prompt`
   (`"Fail with 429 please."`).
3. The `StopFailure` payload had these keys and values:

   | Key | Value |
   |---|---|
   | `session_id` | the `session_id` of item 2 |
   | `transcript_path` | `~/.claude/projects/-work-example/<session id>.jsonl` |
   | `cwd` | `/work/example` |
   | `prompt_id` | the `prompt_id` of item 2 |
   | `effort` | `{"level": "medium"}` |
   | `model` | `"claude-opus-5-5"` |
   | `context_window` | `{"context_window_size": 1000000}` |
   | `hook_event_name` | `"StopFailure"` |
   | `error` | `"rate_limit"` |
   | `last_assistant_message` | `"API Error: Request rejected (429) · This request would exceed your account's rate limit. Please try again later."` |

   The `StopFailure` payload had no `permission_mode` and no `prompt`.
4. The screen showed the API error line of fact 097, item 2, and the idle
   input box `❯ Resend your message to try again`. The screen had no text
   `usage limit`.

## Use

- A hook tool can find the end of a 429 turn with `StopFailure` and
  `error: "rate_limit"`. A tool that waits for `Stop` does not see the end
  of this turn.
- `prompt_id` joins the `StopFailure` payload to the `UserPromptSubmit`
  payload of the same turn.
- `last_assistant_message` holds the text of the API error line on the
  screen.

## Comparison with fact 097

Fact 097 measured Claude Code 2.1.345 with the same 429 answer. It read
the screen and the transcript, not the hooks. The screen of this fact has
the same API error line and the same input box. This fact did not read
the transcript.

## Mechanism

Not known. The source code was not read.

## Incident

None.

## Screens

No corpus screen pins this fact. These fixture files hold the data:

- `fixtures/usage-limit/1/claude/hooks.jsonl`
- `fixtures/usage-limit/1/claude/screen.txt`

The case `claude-stop-failure` of `fixtures/usage-limit/1/cases.json`
checks item 1, the `error` value of item 3, and that
`session_id` is the same in item 2 and item 3. It does not check the
other keys of item 3. The case `claude-screen` checks item 4.

## Not measured

- The real API. A real account at its limit was not measured, so the
  real hooks and the real screen can differ.
- A claude.ai subscription login. This fact used an API key only.
- Other hook events, for example `SessionEnd` and `PreToolUse`. Only the
  four hooks of the method were registered.
- The values of `error` for other failures, for example a 5xx answer.
- A 429 with a short `retry-after` value, which gives retries (fact 097).
  The retries and the hooks during the retries were not measured.
- `claude -p`.
- The time between the 429 request and the `StopFailure` hook.
- macOS and Windows, and other versions of Claude Code.
