# 106. agy -p with stream-json ends a 429 turn with an ERROR result and exit code 3

## Measured

2026-12-16 (UTC), agy (Antigravity CLI) 1.5.25, on Linux (Debian 13,
x64). agy ran with a throwaway `HOME` and a throwaway work folder. agy
used the gateway of the fake model with the wire protocol `openai`. There
was no Google login. The fake model of the kit
(`probes/agent/fake-model.py`) answered on the loopback address. The
answers came from the fake model, not from the real service.
Measured on: real machine.

## Method

1. `tools/make-limit-fixtures.py` ran the case `agy`. Its files are in
   `fixtures/usage-limit/1/agy/`.
2. The fake model got the trigger `Fail with 429` and sent the 429 answer
   of fact 099: HTTP 429, the `rate_limit_exceeded` body,
   `retry-after: 3600` and the `x-ratelimit-*` headers.
3. First, the script ran the prompt `Fail with 429 please.` in the TUI, in
   a private tmux server (120 x 40). It read the screen when the screen
   did not change for 5 s. Then it stopped the TUI.
4. Then the script ran this command in the same home and work folder, in
   a new process session, outside tmux:

   ```
   agy --input-format stream-json --output-format stream-json -p ""
   ```

   It wrote one line on stdin, then closed stdin:

   ```json
   {"event": "user", "message": {"role": "user", "content": "Fail with 429 please."}}
   ```

5. The script read stdout, stderr and the exit code. It kept each stdout
   line that starts with `{`. It replaced the tool list of the `init`
   event with its count, the work folder with `/work/example`, and each
   UUID with a fixed UUID.

## What was measured

1. stdout had four JSON lines, in this order:

   | Line | `event` | Content |
   |---|---|---|
   | 1 | `init` | `conversation_id`, and `init` with `cwd`, `tools` (60 tools) and `permission_mode: "request-review"` |
   | 2 | `step_update` | `step_index: 0`, `state: "DONE"`, `step_type: "user_input"` |
   | 3 | `step_update` | `step_index: 1`, `state: "DONE"`, `step_type: "error_message"` |
   | 4 | `result` | see item 2 |

   Each `step_update` and the `result` had the `conversation_id` of the
   `init` line.
2. The `result` object had these values:

   | Key | Value |
   |---|---|
   | `status` | `"ERROR"` |
   | `response` | `""` |
   | `error` | `request failed (code 429): <the raw body of the 429>` |
   | `duration_seconds` | `0` |
   | `num_turns` | `1` |
   | `usage` | `input_tokens`, `output_tokens`, `thinking_tokens`, `cache_read_tokens` and `total_tokens`, all `0` |
   | `finished_reason` | `"error"` |

3. stderr had two lines:

   ```
   error: request failed (code 429): <the raw body of the 429>
   AGY_ERROR: {"short_error":"request failed (code 429): <the raw body of the 429>","retryable":false,"error_id":"<uuid>-1"}
   ```

   The `error_id` was not the `conversation_id`.
4. The exit code was 3.
5. The TUI screen showed the request failed line of fact 099, item 2,
   with an `Error ID` line, and the idle input prompt `>`.

## Use

- A tool that drives `agy -p` with stream-json can find a failed turn
  with `result.status: "ERROR"` or `finished_reason: "error"`. The text of
  `result.error` has the HTTP status and the raw body.
- The `step_update` with `step_type: "error_message"` comes before the
  `result`.
- The exit code 3 and the `AGY_ERROR` line on stderr also mark the
  failure. The `AGY_ERROR` line is JSON after the prefix `AGY_ERROR: `.
- A 429 gives `retryable: false` with this answer.

## Comparison with fact 099

Fact 099 measured the TUI of the same version with the same 429 answer.
The TUI screen of this fact agrees with it. Fact 099 did not measure
`agy -p`.

## Mechanism

Not known. The source code was not read.

## Incident

None.

## Screens

No corpus screen pins this fact. These fixture files hold the data:

- `fixtures/usage-limit/1/agy/stream.jsonl`
- `fixtures/usage-limit/1/agy/stream-stderr.txt`
- `fixtures/usage-limit/1/agy/stream-exit.txt`
- `fixtures/usage-limit/1/agy/screen.txt`

The cases `agy-stream-result`, `agy-stream-stderr`, `agy-stream-exit` and
`agy-screen` of `fixtures/usage-limit/1/cases.json` check these files.

## Not measured

- The real service. A real account at its limit was not measured, so the
  real records can differ. A Google login and the real gateway can give
  other errors.
- Other bodies, for example the type `insufficient_quota`, and a short
  `retry-after`. The value of `retryable` for them was not measured.
- Retries. This fact did not count the 429 requests.
- The exit codes of other failures, and the exit code of a turn that ends
  with no error.
- `agy -p` with the text output format, and with a prompt as an argument.
- The stdout lines that do not start with `{`. The script did not keep
  them.
- The hooks of agy during this turn.
- macOS and Windows, and other versions of agy.
