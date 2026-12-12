# 099. agy shows the raw body of a 429 as a request failed line

## Measured

2026-12-11 (UTC), agy (Antigravity CLI) 1.5.25, on Linux (Debian 13,
x64). The TUI ran in a private tmux server (120 x 40) with a throwaway
`HOME` and a throwaway work folder. agy used the gateway of the fake model
with the wire protocol `openai` (`AGY_LLM_GATEWAY_URL`), and showed
`Enterprise Gateway` in its header. The fake model of the kit
(`probes/agent/fake-model.py`) answered on the loopback address. The
answers came from the fake model, not from the real service.
Measured on: real machine.

## Method

1. The fake model got the trigger `Fail with 429`. A Chat Completions
   request with tools gets HTTP 429 and the body
   `{"error": {"message": "Rate limit reached for requests. Please try again in 1h0m0s.", "type": "requests", "param": null, "code": "rate_limit_exceeded"}}`.
   The headers are `retry-after: 3600`, `x-ratelimit-limit-requests: 60`,
   `x-ratelimit-remaining-requests: 0` and
   `x-ratelimit-reset-requests: 1h0m0s`.
2. The prompt `Fail with 429 please.` ran in the TUI after the folder
   trust question. The screen was read for 60 s after the prompt. The fake
   model ran with `--log-times`.
3. After the run, these files in
   `$HOME/.gemini/antigravity-cli/` were read: the CLI log `log/cli-*.log`,
   the transcript
   `brain/<conversation id>/.system_generated/logs/transcript.jsonl` and
   the `steps` table of `conversations/<conversation id>.db` (SQLite).

## What was measured

1. One 429 request reached the fake model. agy did not retry in 60 s. The
   CLI log wrote the error 4 ms after the request. The error line was on
   the screen at the first read, 10 s after the prompt.
2. The end screen is a generic error line with the raw body, not a usage
   limit screen. The Error ID is replaced with `<error id>`:

   ```
   > Fail with 429 please.
   ⚠ request failed (code 429): {"error": {"message": "Rate limit reached for requests. Please try again in 1h0m0s.",
   "type": "requests", "param": null, "code": "rate_limit_exceeded"}}
   Error ID: <error id>
   ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
   >
   ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
   ? for shortcuts                                                                                            fixture-model
   ```

   The `⚠` line and the body have the colour 31 (red). The `Error ID` line
   has the colour 90 (grey). The input prompt `>` came back.
3. The Error ID is the ID in the metadata of the error step (item 5),
   with `-1` after it.
4. `transcript.jsonl` had only the `USER_INPUT` step. It had no record of
   the error.
5. The `steps` table had a second step: `step_type` 17, `status` 3, and
   `error_details` NULL. Its `step_payload` holds the text
   `Agent execution terminated due to error.`, the text
   `request failed (code 429): <the body>` and the Error ID.
6. The CLI log had two lines of the level `E` from `errorreport.go`:
   `agent executor error: generating and executing: request failed (code 429): <the body>`.

## Use

- With this fake answer, the screen showed the HTTP status and the raw
  body. This fact did not measure whether agy reads a field of the body. A tool can find this state with `request failed (code
  429)` on the screen, or in the CLI log.
- The transcript JSONL does not record the error. The conversation
  database and the CLI log do.

## Mechanism

Not known. The source code was not read.

## Incident

None.

## Screens

No corpus screen pins this fact.

## Not measured

- The real service. A real account at its limit was not measured, so the
  real screen can differ. A Google login and the real gateway can give a
  quota screen of their own.
- Other bodies, for example the type `insufficient_quota`, and a short
  `retry-after`.
- A retry after more than 60 s.
- opencode on the same answer.
- macOS and Windows, and other versions of agy.
