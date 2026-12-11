# 098. Codex shows its usage limit screen for a usage_limit_reached 429

## Measured

2026-12-11 (UTC), Codex CLI 0.177.1, on Linux (Debian 13, x64). The TUI
ran in a private tmux server (120 x 40) with a throwaway `HOME`, a
throwaway `CODEX_HOME` and a throwaway work folder. The model provider was
the fake provider of the kit, with `requires_openai_auth = false` and a
dummy key. There was no ChatGPT login. `TZ` was not set, so the local
time was UTC. The fake model of the kit (`probes/agent/fake-model.py`)
answered on the loopback address. The answers came from the fake
model, not from the real service.
Measured on: real machine.

## Method

1. The fake model got the trigger `Fail with 429`. A Responses API
   request gets HTTP 429 and the body
   `{"error":{"type":"usage_limit_reached","message":"The usage limit has been reached","plan_type":"plus","resets_at":<epoch>,"resets_in_seconds":3600}}`.
   The headers are `retry-after: 3600`, `x-codex-primary-used-percent:
   100`, `x-codex-primary-window-minutes: 300`,
   `x-codex-primary-reset-at` (the request time plus 3600 s),
   `x-codex-secondary-used-percent: 50`,
   `x-codex-secondary-window-minutes: 10080` and
   `x-codex-secondary-reset-at` (the request time plus one week).
2. The prompt `Fail with 429 please.` ran in the TUI. The fixture config
   has `request_max_retries = 0`. The screen was read for 20 s after the
   prompt. The fake model ran with `--log-times`.
3. `codex exec --skip-git-repo-check "Fail with 429 please."` ran one
   more time with `request_max_retries = 3` in the config.
4. After the TUI run, the session rollout
   `$CODEX_HOME/sessions/YYYY/MM/DD/rollout-*.jsonl` was read.

## What was measured

1. The TUI sent one 429 request. With `request_max_retries = 3`,
   `codex exec` also sent one request. Codex did not retry the
   `usage_limit_reached` answer.
2. The end screen is the usage limit screen of Codex. The request came at
   21:21:49 UTC. The work path is replaced with `/work/example`, and the
   footer line is joined into one line:

   ```
   › Fail with 429 please.
   ■ You’ve hit your usage limit. Upgrade to Pro (https://chatgpt.com/explore/pro), visit https://chatgpt.com/settings/
   usage to purchase more credits or try again at 10:21 PM.
                                                                               ⚠ 5h limit: only <1% left · resets at 22:21
   ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
   › Ask Codex to do anything
   ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
     GPT-6.2-Sol default · /work/example · Fixture
     ← for agents · ? for shortcuts                                                               ⚠ 1 warning · f2 to view
   ```

   The line with `■` has the colour 1 (red). The line `⚠ 5h limit` has
   the colour 179 and bold text. The time `10:21 PM` and the time `22:21`
   are the reset time, one hour after the request, in local time.
3. `codex exec` wrote the same text two times on stderr, each time after
   `ERROR: `, and ended with exit code 1.
4. The rollout had two events for the turn, in addition to the usual
   records:
   - `event_msg` with `payload.type: "token_count"`, `info: null` and
     `rate_limits`: `limit_id: "codex"`, `primary: {used_percent: 100.0,
     window_minutes: 300, resets_at: <the reset time>}`, `secondary:
     {used_percent: 50.0, window_minutes: 10080, resets_at: <one week
     later>}`, `plan_type: null`, `credits: null`,
     `rate_limit_reached_type: null`.
   - `event_msg` with `payload.type: "task_complete"`,
     `last_agent_message: null` and `error: {message: <the text of the
     screen line>, codex_error_info: "usage_limit_exceeded"}`.

   The rollout had no event with the type `error`.

## Use

- Codex showed the usage limit screen for a 429 with the
  `usage_limit_reached` body and the `x-codex-*` headers together, also
  with no ChatGPT login. This fact did not measure which of the two
  causes the screen. A tool can find this state on the screen with
  `You’ve hit your usage limit` (with the typographic apostrophe U+2019),
  and in the rollout with `codex_error_info: "usage_limit_exceeded"` in
  `task_complete`.
- The `rate_limits` of the `token_count` event hold the values of the
  `x-codex-*` headers. `primary.used_percent: 100.0` marks the limit.

## Mechanism

Not known in detail. The binary has the error types `usage_limit_reached`
and `usage_not_included`, and the header names `x-codex-primary-*` and
`x-codex-secondary-*`. The source code was not read. This fact cannot say
if the reset time on the screen came from `resets_at` of the body or from
`x-codex-primary-reset-at`: both had the same value.

## Incident

None.

## Screens

No corpus screen pins this fact.

## Not measured

- The real service. A real account at its limit was not measured, so the
  real screen can differ.
- A ChatGPT login.
- Other `plan_type` values. The text `Upgrade to Pro` can depend on
  `plan_type: "plus"`.
- The error type `usage_not_included`, a 429 with no body, and the header
  `x-codex-rate-limit-reached-type`.
- What the warning behind `⚠ 1 warning` is.
- macOS and Windows, and other versions of Codex.
