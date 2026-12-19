# 108. A Claude Code dialog waits while the box holds unsent text

## Measured

2026-12-19 (UTC), Claude Code 2.1.353, on Linux (Debian 13, x64). The kit
step `unsent-claude-manual@tmux` ran with the home mode `fixture`: a
throwaway `HOME`, a private tmux server (120 x 40) and the fake model of
the kit (`probes/agent/fake-model.py`). No real model ran. The step ended
with `ok`. Before the step existed, the same sequence ran in three
sessions with `kit session` commands, with the same version and home
mode.
Measured on: real machine.

## Method

1. The session started with `--permission-mode manual` and a
   `PreToolUse` hook (matcher `Bash`) that runs `sleep 5`. The hook holds
   the turn busy for 5 s before the dialog.
2. The step sent the prompt `Create a file named agent-signals-test.txt
   with the shell command touch agent-signals-test.txt.` and Enter. The
   fake model answered with a `Bash` call.
3. At once, the step typed `This text waits in the box.` with no Enter,
   and kept the screen 1 s later ("unsent text").
4. It waited for the dialog, kept the screen ("dialog"), and held it for
   30 s.
5. It sent Enter, and kept the screen 2 s later ("after Enter"). Then it
   sent Esc.
6. In one `kit session` run, the key `1` was sent in place of Enter at
   step 5.

## What was measured

1. The screen "unsent text", while the hook ran: the spinner line was
   `* Stewing… (running PreToolUse hook · 3s · ↓ 1 tokens)`, the box held
   the text, and the footer line under the box was only
   `⏸ manual mode on`. The footer had no `esc to interrupt`.
2. The screen "dialog": the dialog drew above the box. No option had the
   selection mark `❯`. The footer of the dialog was
   `Send or clear your message to answer · ctrl+s to stash`. The box under
   the dialog still held the text, and its footer line was
   `⏸ manual mode on`.
3. The screen "after Enter": the text showed as a message above the
   dialog (`❯ This text waits in the box.`), and the box was gone. The
   dialog had `❯ 1. Yes` and the footer `tab to amend · esc to cancel`
   (fact 107).
4. After Esc, the command did not run (`Did not run 1 call`,
   `Interrupted · What should Claude do instead?`). Then the text went to
   the model as the next prompt, and the session became idle. The work
   folder had no `agent-signals-test.txt`.
5. With the key `1` in place of Enter (item 6 of the method), the `1` went
   into the box (`❯ unsent note1`). The dialog kept the footer
   `Send or clear your message to answer · ctrl+s to stash`, and no file
   was made.
6. Two of the `kit session` runs sent Enter, and gave the same screens as
   items 2 and 3. One of them had no hook: the fake model answered at
   once, and the dialog came while the text was in the box, with the same
   footer. The third run is item 5.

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
  is not in the corpus for this reason.

## Incident

None. This fact measures the finding 35 of `docs/release-drift.md`.

## Screens

- `permission-unsent-text-linux-v2-1-353`: the dialog of item 2.
- `permission-unsent-sent-linux-v2-1-353`: the screen of item 3.

## Not measured

- Questions (`AskUserQuestion`). The release note names them too.
- Clearing the text with `C-u` or Esc, and `ctrl+s` (stash).
- Whether the busy footer had `esc to interrupt` with text in the box
  before 2.1.339. No older version ran.
- A real model, the pty backend, macOS and Windows.
