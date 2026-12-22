# 108. A Claude Code dialog waits while the box holds unsent text

## Measured

2026-12-19 (UTC), Claude Code 2.1.353, on Linux (Debian 13, x64). The kit
step `unsent-claude-manual@tmux` ran with the home mode `fixture`: a
throwaway `HOME`, a private tmux server (120 x 40) and the fake model of
the kit (`probes/agent/fake-model.py`). No real model ran. The step ended
with `ok`. Its screens "dialog" and "after Enter" are in the corpus. The
same day, sessions with `kit session` commands, the same version and the
same home mode gave the records in `fixtures/claude-drift-2-1-353/`
(README.md there tells how they were made).
Measured on: real machine.

## Method

1. The session started with `--permission-mode manual` and a
   `PreToolUse` hook (matcher `Bash`) that runs `sleep 5`. The hook holds
   the turn busy for 5 s before the dialog.
2. The prompt asked for a file, and Enter sent it. The fake model
   answered with a `Bash` call (`touch agent-signals-test.txt`).
3. At once, text was typed in the box with no Enter: `This text waits in
   the box.` in the step, `unsent note` in the records.
4. The step waited for the dialog, kept it, and held it for 30 s. Then it
   sent Enter, kept the screen 2 s later, and sent Esc.
5. In the records, session 4 sent the key `1` to the dialog before Enter,
   session 3 did the same sequence with no hook, and session 5 kept the
   screen while the hook ran.

## What was measured

1. While the hook ran, with text in the box (record
   `unsent-hook-busy.screen`), the spinner line was `✻ Elucidating…
   (running PreToolUse hook · 3s · ↓ 1 tokens)`, the box held the text,
   and the footer line under the box was only `⏸ manual mode on`. The
   footer had no `esc to interrupt`.
2. The dialog drew above the box (screen
   `permission-unsent-text-linux-v2-1-353`). No option had the selection
   mark `❯`. The footer of the dialog was
   `Send or clear your message to answer · ctrl+s to stash`. The box under
   the dialog still held the text, and its footer line was
   `⏸ manual mode on`.
3. After Enter (screen `permission-unsent-sent-linux-v2-1-353`), the text
   showed as a queued message above the dialog
   (`❯ This text waits in the box.`), and the box was gone. The dialog had
   `❯ 1. Yes` and the footer `tab to amend · esc to cancel` (fact 107).
4. After Esc (record `unsent-hook-after-esc.screen`), the command did not
   run (`Did not run 1 call`, `Interrupted · What should Claude do
   instead?`). Then the queued message went to the model as the next
   prompt, and the session became idle. `work-files.txt` shows no file in
   the work folder of session 4.
5. The key `1` went into the box (record
   `unsent-hook-after-key-1.screen`: `❯ unsent note1`). The dialog kept
   the footer `Send or clear your message to answer · ctrl+s to stash`,
   and `work-files.txt` shows no file in the work folder after the key.
6. With no hook (session 3), the fake model answered at once, and the
   dialog came while the text was in the box, with the same footer as
   item 2 (record `unsent-no-hook-dialog.screen`). Enter and Esc gave the
   screens of items 3 and 4 (records `unsent-no-hook-after-enter.screen`
   and `unsent-no-hook-after-esc.screen`).

## Mechanism

The release notes of 2.1.339 say: "Changed permission prompts and
questions to wait while you have an unsent message". The dialog shows,
but it takes no answer while the box holds text. Keys go to the box. The
source code was not read.

## Use

- A tool that types text into the box and then waits for a dialog still
  sees the question and the options, but the dialog takes no answer.
  A digit goes to the box, not to the dialog (facts 4 and 74).
- The footer `Send or clear your message to answer` tells this state.
  The selection mark `❯` is missing on the options.
- While the box holds text, the busy footer has no `esc to interrupt`.
  The kit regexes then read the busy screen of item 1 as idle: the idle
  regex matches `mode on`, and the busy regex does not match. This screen
  is not in the corpus for this reason. The record shows it.

## Incident

None. This fact measures the finding 35 of `docs/release-drift.md`.

## Screens

- `permission-unsent-text-linux-v2-1-353`: the dialog of item 2.
- `permission-unsent-sent-linux-v2-1-353`: the screen of item 3.
- The records of items 1, 4, 5 and 6 are in
  `fixtures/claude-drift-2-1-353/`.

## Not measured

- Questions (`AskUserQuestion`). The release note names them too.
- Clearing the text with `C-u` or Esc, and `ctrl+s` (stash).
- Whether the busy footer had `esc to interrupt` with text in the box
  before 2.1.339. No older version ran.
- A real model, the pty backend, macOS and Windows.
