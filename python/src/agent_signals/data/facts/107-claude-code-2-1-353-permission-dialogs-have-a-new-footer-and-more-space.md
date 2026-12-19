# 107. Claude Code 2.1.353 permission dialogs have a new footer and more space

## Measured

2026-12-19 (UTC), Claude Code 2.1.353 (npm `@anthropic-ai/claude-code`,
tag `latest`), on Linux (Debian 13, x64). The kit steps
`shell-claude-manual@tmux`, `write-claude-manual@tmux` and
`permission-claude@tmux` ran in one run with the home mode `fixture`: a
throwaway `HOME`, a private tmux server (120 x 40) and the fake model of
the kit (`probes/agent/fake-model.py`). No real model ran. Each step ended
with `ok`. The trust dialog was read with `kit session screen` in a
session of the same version and home mode.
Measured on: real machine.

## What was measured

1. The shell command dialog (`shell-claude-manual`, `Bash` call
   `touch agent-signals-test.txt`, mode manual). The lines from the
   title to the footer, with each dashed frame line shortened to
   `╌╌╌╌`:

   ```
    Bash command
    Create the test file

   ╌╌╌╌
    touch agent-signals-test.txt
   ╌╌╌╌

    Do you want to proceed?
    ❯ 1. Yes
      2. Yes, and always allow access to /work/example/shell-claude-manual-tmuxfrom
           this project
      3. Yes, and switch to auto mode · auto mode handles these prompts for you
      4. No

    tab to amend · esc to cancel
   ```

2. Compared with the screen `permission-bash-v2-1-325` (2.1.325, the
   same fake model call):
   - The tip line `Tip: auto mode handles these prompts for you — choose
     "switch to auto mode" below` is gone.
   - A blank line comes before and after the dashed frame of the command.
   - The footer `Esc to cancel · Tab to amend` is now
     `tab to amend · esc to cancel`: lower case, and the other order.
   - The question `Do you want to proceed?`, the four options, their
     digits and their order did not change. `4.` is still "No" (fact 33).
3. The file write dialog (`write-claude-manual`, `Write` call for
   `agent-signals-write.txt`) has the same three options as the screen
   `permission-write-linux-v2-1-330`, and `3.` is still "No". It has the
   same two changes: a blank line before the frame of the file name and
   after the frame of the content, and the footer
   `tab to amend · esc to cancel`.
4. The dialog of `permission-claude` (prompt `Create a file named
   agent-signals-test.txt that holds the word hello.`) was the shell
   command dialog of item 1, because the fake model answers that prompt
   with a `Bash` call.
5. The folder trust dialog on a new work folder:

   ```
    Trust this folder?

    /work/example

    Files here can run code without asking. Learn more

    ❯ No, exit
      Yes, I trust this folder

    enter to confirm · esc to cancel
   ```

   The pre answers of the kit (`[❯>] No, exit=>Down` and
   `[❯>] Yes, I trust this folder=>Enter`) still matched, and each step
   reached the idle screen.
6. The regexes of `steps.tsv` still worked: the dialog regex matches
   `Do you want to`, and the wait regex `Do you want to
   (create|make|proceed|edit)` found each dialog. The pattern
   `^ *(Esc to cancel|...)` of the dialog regex no longer matches the
   footer, because the footer starts with `tab`.

## Mechanism

The release notes of 2.1.337 say: "Improved the spacing and wording of
permission prompts: shorter for shell commands and plan mode, with the
command set apart [...]". Items 1 to 3 agree: the shell dialog lost the
tip line, and blank lines set the command apart. The source code was not
read.

## Incident

None. This fact measures the finding 34 of `docs/release-drift.md`.

## Screens

- `permission-bash-linux-v2-1-353`: the shell command dialog of item 1.
- `permission-write-linux-v2-1-353`: the file write dialog of item 3.

## Not measured

- A real model. The fake model chose the calls, so a real model can give
  other commands and other dialog texts.
- The plan mode dialog. The release note names it, but no step ran in
  plan mode.
- The versions between 2.1.330 and 2.1.353. This fact does not say which
  version made each change.
- The trust dialog of an earlier version in the same conditions, so item
  5 does not say what changed there.
- A digit or Esc as the answer on 2.1.353. The steps sent Esc and saw the
  idle screen after it; the digits `1` to `4` were not sent to these
  dialogs.
- The pty backend, macOS and Windows.
