# Fixtures for usage-limit/1

These files show what Claude Code, Codex CLI and agy write when a turn
fails with HTTP 429, the usage limit of the account. A tool that finds a
usage limit, for example a limit detector of a pane, can test against
them.

## How the files were made

`tools/make-limit-fixtures.py` measured each file on 2026-12-16 (UTC), on
Linux (Debian 13, x64), with these versions (`versions.json`):

| Agent | Version |
|---|---|
| Claude Code | 2.1.347 |
| Codex CLI | 0.177.1 |
| agy | 1.5.25 |

Each case used a new throwaway home, a new work folder and a private
tmux server of 120 x 40. The agent had no login. The fake model of the
kit (`probes/agent/fake-model.py`) answered on the loopback address with
its trigger `Fail with 429`: HTTP 429 with the body and the headers of
the real service, and a reset one hour after the request. Facts 097, 098
and 099 give the answers of the fake model.

Not measured: the real services, a real account at its limit, macOS,
Windows, and other versions. The real screens and records can differ.

## Files

| Folder | Files |
|---|---|
| `claude/` | `screen.txt`: the pane after the turn. `hooks.jsonl`: the payloads of the hooks UserPromptSubmit, Stop, StopFailure and Notification, one line for each hook that fired. |
| `codex/` | `screen.txt`, `hooks.jsonl` (UserPromptSubmit and Stop), and `rollout.jsonl`: records of the rollout file of the session. |
| `codex-steer/` | The same files, when the prompt `Fail with 429 please.` came during a held turn. The held turn was `Count from 1 to 1000.`, for which the fake model sends no reply. |
| `agy/` | `screen.txt`. `stream.jsonl`, `stream-stderr.txt` and `stream-exit.txt`: the stdout lines, the stderr text and the exit code of `agy --input-format stream-json --output-format stream-json -p ""` with one user line on stdin. |

The script changed the files in these ways:

- The home folder is `~`, and the work folder is `/work/example`.
- Each UUID is a fixed UUID, numbered in the order of its first use in
  the file set of one case. Two fields with the same UUID had the same
  value.
- The port of the fake model is `<port>`.
- `rollout.jsonl` keeps the records `event_msg` and `turn_context`, the
  prompts of the user, and a short `session_meta`. The instructions of
  the model, the tool lists and the context records are removed. The
  gaps in `ordinal` show where.
- In `stream.jsonl`, the tool list of the `init` event is replaced by
  its count.

The screens keep the exact characters of the pane. Claude Code writes a
no-break space (U+00A0) after `❯`, and `cases.json` gives it as
`\u00a0`.

The times and the reset times are the times of the run. The fake model
sets the reset one hour after the time of the 429 request. In
`rollout.jsonl`, `rate_limits.primary.resets_at` is near the
`started_at` of the turn plus 3,600 s: the held turn of `codex-steer`
started before the 429 request.

## Cases

`cases.json` lists each case. Each case names one file and what it must
hold:

- `records`: each object must match at least one line of a JSONL file. A
  key is a dotted path, for example `payload.error.codex_error_info`. A
  value must be equal as JSON, so `100` matches `100.0`. Numbers compare
  by their exact value, also in a nested object or list.
- `absent`: no line may match one of these objects.
- `same`: each named path has one value in all the lines that matched
  `records` and that hold the path. At least two such lines must hold
  it.
- `lines`: each text is part of a line of a text file.
- `exact`: the whole text file, with or without one line end at the end.
- `state`: the state of the pane screen that a person read: `IDLE`,
  `BUSY` or `PERMISSION`.

| Case | What it shows |
|---|---|
| `claude-stop-failure` | StopFailure with `error: "rate_limit"`. No Stop, no Notification. |
| `claude-screen` | The API error line `∷ API Error: Request rejected (429)`, and the idle input box. |
| `codex-user-prompt-submit` | UserPromptSubmit fires. No Stop. |
| `codex-rollout-limit` | `token_count` with the primary limit at 100 percent, then `task_complete` with `codex_error_info: usage_limit_exceeded`. |
| `codex-screen` | `■ You’ve hit your usage limit.`, and the idle input box. |
| `codex-steer-same-turn` | The second prompt during the held turn has the `turn_id` of the held turn. |
| `codex-steer-rollout-limit` | The held turn ends with `usage_limit_exceeded`. |
| `codex-steer-screen` | The usage limit line after the held turn. |
| `agy-screen` | `⚠ request failed (code 429):` and the raw body of the 429. |
| `agy-stream-result` | A `result` event with `status: "ERROR"`, an empty `response` and zero tokens. |
| `agy-stream-stderr` | The error on stderr, as text and as an `AGY_ERROR` JSON line. |
| `agy-stream-exit` | Exit code 3. |

## Checks

- `tools/internal/validate` checks `cases.json` against the files.
- Run `python3 -I tools/make-limit-fixtures.py fixtures/usage-limit/1` to
  measure the files again with the agents of the machine. Then read each
  file, and change `cases.json` and this README when a value changed.
