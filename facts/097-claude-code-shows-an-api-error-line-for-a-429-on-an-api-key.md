# 097. Claude Code shows an API error line for a 429 on an API key

## Measured

2026-12-11 (UTC), Claude Code 2.1.345, on Linux (Debian 13, x64). The
interactive mode ran in a private tmux server (120 x 40) with a throwaway
`HOME`, a throwaway `CLAUDE_CONFIG_DIR`, a throwaway work folder and the
fake API key of the kit. The header line showed `API Usage Billing`. The
fake model of the kit (`probes/agent/fake-model.py`) answered on the
loopback address. The answers came from the fake model, not from the
real API.
Measured on: real machine.

## Method

1. The fake model got the trigger `Fail with 429`. A Messages API request
   with tools gets HTTP 429 and the body
   `{"type":"error","error":{"type":"rate_limit_error","message":"This request would exceed your account's rate limit. Please try again later."},"request_id":"..."}`.
   The headers are `request-id`, `retry-after: 3600`,
   `anthropic-ratelimit-unified-status: rejected`,
   `anthropic-ratelimit-unified-reset` (the request time plus 3600 s),
   `anthropic-ratelimit-unified-representative-claim: five_hour`,
   `anthropic-ratelimit-unified-5h-status: rejected`,
   `anthropic-ratelimit-unified-5h-reset` and
   `anthropic-ratelimit-unified-5h-utilization: 1.0`. There is no overage
   header.
2. The prompt `Fail with 429 please.` ran in the interactive mode two
   times: once with the default retry count, and once with
   `CLAUDE_CODE_MAX_RETRIES=0`. The screen was read for 30 s after the
   prompt. The fake model ran with `--log-times`.
3. To find what stops the retries, `claude -p "Fail with 429 please."
   --output-format json` ran on two copies of the fake model that were
   not committed. Copy A sent `retry-after: 5` and the same unified
   headers. Copy B sent `retry-after: 5` and no unified header. Each copy
   ran with `CLAUDE_CODE_MAX_RETRIES=2`. Copy A ran also with the default
   retry count, for at most 150 s. The committed fake model ran also with
   `claude -p` and the default retry count.
4. After each run, the transcript
   `$CLAUDE_CONFIG_DIR/projects/<key>/<session id>.jsonl` and
   `$CLAUDE_CONFIG_DIR/sessions/<pid>.json` were read.

## What was measured

1. With `retry-after: 3600`, one 429 request reached the fake model, with
   the default retry count and with `CLAUDE_CODE_MAX_RETRIES=0`. The turn
   ended at once: the next request (a request with no tools) came 22 ms
   after the 429. The screen did not change in the next 30 s. In
   `claude -p`, the run ended in 0.2 s with exit code 1.
2. The end screen is an API error line, not a usage limit screen. The
   line has the colour 211 and italic text:

   ```
   ❯ Fail with 429 please.
   ∷ API Error: Request rejected (429) · This request would exceed your account's rate limit. Please try again
     later.
   ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
   ❯ Resend your message to try again
   ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
     ⏸ manual mode on · ? for shortcuts
   ```

   The screen had no text "usage limit", "session limit" or "resets".
   `sessions/<pid>.json` had `status: "idle"`.
3. The transcript ended the turn with one record of the type `assistant`:

   | Field | Value |
   |---|---|
   | `isApiErrorMessage` | `true` |
   | `error` | `"rate_limit"` |
   | `apiErrorStatus` | `429` |
   | `apiErrorType` | `"rate_limit_error"` |
   | `apiErrorIsTransient` | `false` |
   | `requestId` | the `request-id` header |
   | `message.model` | `"<synthetic>"` |
   | `message.content` | one `text` block with the text of the screen line, from `API Error:` to `later.` |
   | `failedResponseHadNoToolCall` | `true` |

   The record has no field `apiError`. With one request there was no
   record of the type `system`.
4. With `retry-after: 5`, Claude Code retried. With
   `CLAUDE_CODE_MAX_RETRIES=2`, copy A and copy B each got 3 requests.
   The `system` records had `subtype: "api_error"` and `retryInMs` 5553
   and 5673 (copy A), 5152 and 5527 (copy B). Their `error.rateLimits`
   was `{"rateLimitType": "five_hour", "resetsAt": <the reset header>}`
   for copy A and `null` for copy B. The end record was the record of
   item 3 for both copies.
5. With `retry-after: 5` and the default retry count, copy A got 9
   requests in 150 s. The times between them were 5.6, 5.6, 5.6, 5.2,
   9.2, 19.7, 32.7 and 36.2 s. The time limit of 150 s stopped the run.
6. The `result` line of `claude -p` had `is_error: true`,
   `terminal_reason: "api_error"`, `api_error_status: 429`,
   `api_error_type: "rate_limit_error"`, and the text of item 2 in
   `result`.

## Use

- On an API key login, a 429 with the unified headers gives the API error
  line of item 2. A tool that looks only for a usage limit screen does
  not see this state.
- In the transcript, `error: "rate_limit"` and `apiErrorStatus: 429`
  separate this record from a 5xx record (`error: "server_error"`, fact
  96).
- The `retry-after` value controls the retries. With 3600 s, Claude Code
  did not retry. With 5 s, it retried. The unified headers did not change
  the retry count or the end record. They only filled
  `error.rateLimits` of the `system` record.

## Comparison with docs/detection.md

`docs/detection.md` gives the 429 record that aw saw: an assistant record
with `isApiErrorMessage: true`, an `apiError` field and
`apiErrorStatus: 429`. The record of item 3 has `isApiErrorMessage` and
`apiErrorStatus: 429`, but no `apiError` field. This fact cannot say if
the aw record came from a claude.ai login or from a later version.

## Mechanism

Not known. The binary has the texts of a usage limit screen, for example
`You've hit your session limit` and `Usage limit reached`. They did not
show on the API key login. The source code was not read. The highest
`retry-after` value that Claude Code waits for was not measured.

## Incident

None.

## Screens

No corpus screen pins this fact.

## Not measured

- The real API. A real account at its limit was not measured, so the
  real screen can differ.
- A claude.ai subscription login. The usage limit screen can need it.
  This fact used an API key only.
- The overage headers (`anthropic-ratelimit-unified-overage-*`), and other
  values of `representative-claim`, for example `seven_day`.
- The highest `retry-after` value that gives a retry. Only 5 s and 3600 s
  ran.
- The interactive mode with `retry-after: 5`. Only `claude -p` ran with
  copy A and copy B.
- macOS and Windows, and other versions of Claude Code.
