# Records of Claude Code 2.1.353 for the facts 107 to 110

These files back the claims of the facts 107 to 110 that the kit steps do
not show. They are records, not test fixtures of a spec.

## How the files were made

On 2026-12-19 (UTC), on Linux (Debian 13, x64), with Claude Code 2.1.353
(npm `@anthropic-ai/claude-code`). One script drove four sessions, and a
second script one more session, with `kit session` commands only (`start`, `send`, `key`, `wait`, `screen`,
`stop`), each with the home mode `fixture`: a throwaway `HOME`, a new
work folder, a private tmux server (120 x 40) and the fake model of the
kit (`probes/agent/fake-model.py`). No real model ran.

1. Session 1, arguments `--permission-mode manual --settings JSON`. The
   JSON added a `PreToolUse` hook (matcher `Bash`) and a `Stop` hook. Each
   hook appended its input to one file. The script kept the trust dialog,
   accepted it, sent `Reply with the word ok.`, then `Create a file named
   agent-signals-test.txt that holds the word hello.`, and sent `1` to the
   dialog.
2. Session 2, no argument. The script kept `settings.json` of
   `CLAUDE_CONFIG_DIR`, opened `/plugin`, went to the tab `Built-in`, and
   sent Space on `Spinner verbs`. It kept `settings.json` again, sent Esc,
   then sent `Count from 1 to 2000, with one number on each line.`.
3. Session 3, `--permission-mode manual`, no hook. The script sent the
   prompt of item 1 and Enter, then typed `unsent note` at once with no
   Enter. Then it sent Enter, then Esc.
4. Session 4, `--permission-mode manual` and a `PreToolUse` hook that runs
   `sleep 5`. The script sent the prompt and Enter, typed `unsent note`,
   and waited 8 s. Then it sent `1`, then Backspace, Enter and Esc.
5. Session 5, the arguments of session 4. The script sent the prompt and
   Enter, typed `unsent note`, and kept the screen 2 s later, while the
   hook ran.

## Edits

- Each work folder path is `/work/example`.
- In `hooks.jsonl`: `session_id`, `prompt_id` and `tool_use_id` are fixed
  values, `cwd` is `/work/example`, and `transcript_path` is a path below
  `~/.claude/projects/-work-example/`. The other values are as measured.
- The screens are the output of `kit session screen`, with no other edit.

## Files

| File | Session | Fact |
|---|---|---|
| `trust-dialog.screen` | 1 | 107 |
| `hooks.jsonl` | 1: `Stop`, `PreToolUse`, `Stop` | 110 |
| `plugin-builtin.screen` | 2: the tab `Built-in` | 109 |
| `plugin-verbs-off.screen` | 2: after Space on `Spinner verbs` | 109 |
| `settings-before.json`, `settings-after.json` | 2: before and after Space | 109 |
| `plugin-closed.screen` | 2: after Esc | 109 |
| `busy-verbs-off-from-plugin.screen` | 2: the busy screen | 109 |
| `unsent-no-hook-dialog.screen` | 3: 6 s after the text | 108 |
| `unsent-no-hook-after-enter.screen` | 3: 3 s after Enter | 108 |
| `unsent-no-hook-after-esc.screen` | 3: 5 s after Esc | 108 |
| `unsent-hook-busy.screen` | 5: 2 s after the text, while the hook runs | 108 |
| `unsent-hook-dialog.screen` | 4: 8 s after the text | 108 |
| `unsent-hook-after-key-1.screen` | 4: 2 s after `1` | 108 |
| `unsent-hook-after-enter.screen` | 4: after Backspace and Enter | 108 |
| `unsent-hook-after-esc.screen` | 4: 5 s after Esc | 108 |
| `work-files.txt` | 1, 3, 4: the files in the work folder | 108, 110 |

`work-files.txt` has one line for session 1 (after `1`), one for session
3 (after Esc), and two for session 4 (after `1`, then after Esc).

## Not measured

A real model, macOS, Windows, the pty backend and other versions.
