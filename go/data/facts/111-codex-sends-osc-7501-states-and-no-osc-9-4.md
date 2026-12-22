# 111. Codex sends OSC 7501 states and no OSC 9;4

## Measured

2026-12-19 (UTC), Codex CLI 0.175.0 and 0.178.0 (npm `@openai/codex`, the
binary `x86_64-unknown-linux-musl`), on Linux (Debian 13, x86_64). The
agent kit 0.31.0 ran with the home mode `fixture`: a throwaway `HOME`, no
login, the fake provider of the kit, and the fake model of the kit
(`probes/agent/fake-model.py`) on the loopback address. The work folders
were outside the temp folders, with no `.codex` folder above them.
`kit trace permission-codex@tmux --checks terminal` recorded the raw
output bytes of the pane (`tmux pipe-pane -O`) in `terminal.cast`. One run
for each version. Measured on: real machine.

## Conditions

- An earlier run of the same steps is not used here. In that run, the
  default work root of the kit was under the home folder of the account,
  because the run folder was in a temp folder. Then the kit named a
  `.codex/config.toml` three folders above the work folder as a project
  file.
- The runs of this fact set `AGENT_SIGNALS_WORK` to a folder with no
  `.codex` folder above it.

## What was measured

1. The step started Codex with `-a on-request -s read-only` in a new work
   folder, sent the prompt "Create a file named agent-signals-test.txt
   that holds the word hello.", waited for the approval dialog, and sent
   Escape after the guided watch.
2. Both versions sent the same OSC 7501 sequences, in this order, each
   ended with `ESC \`:

   | When | Sequence |
   |---|---|
   | The first idle box | `ESC ] 7501;state=idle:app=codex` |
   | The prompt was sent | `ESC ] 7501;state=working:app=codex` |
   | The approval dialog | `ESC ] 7501;state=blocked:app=codex:kind=permission` |
   | Escape on the dialog | `ESC ] 7501;state=working:app=codex` |
   | The idle box after the turn | `ESC ] 7501;state=idle:app=codex` |

3. The `blocked` sequence came 0.4 s (0.175.0) and 0.8 s (0.178.0) before the dialog text
   "Would you like to" in the stream.
4. Both versions also set the window title with OSC 0 (`ESC ] 0;TEXT
   BEL`). While a turn worked, TEXT started with a braille spinner
   character. While the approval dialog showed, TEXT changed each second
   between `[ ! ] Action Required | <title> | <folder>` and
   `[ . ] Action Required | <title> | <folder>`. `<title>` was the thread
   title from the fake model, and `<folder>` was the name of the work
   folder.
5. Neither stream had an OSC 9;4 sequence (`ESC ] 9;4`), an OSC 9
   sequence, or an OSC 777 sequence. The other OSC sequences were the
   color queries OSC 10 and OSC 11 at the start.
6. Neither run showed a startup dialog. No step of the two runs showed
   the folder trust dialog or the update dialog (28 step files). The fake
   home sets `check_for_update_on_startup = false`. So these runs did not
   show what Codex sends for a pending startup dialog (finding 38 of
   `docs/release-drift.md`, the change "#64384 Report pending startup
   dialogs through terminal program status" of 0.174.0).

## Mechanism

OSC 7501 is a terminal program status: a terminal or a multiplexer can
read `state` without a parse of the screen. The window title with
`Action Required` is a second signal for the same wait.

## Incident

None recorded.

## Screens

No corpus screen pins this fact: a screen does not keep OSC sequences.

## Not measured

- A startup dialog: the folder trust dialog, the update dialog and the
  hooks review dialog. Thus the OSC 7501 state of a pending startup
  dialog is not known.
- A real login, a real model, and the real home folder.
- Other Codex versions, for example 0.173.0 before the change of 0.174.0.
- macOS, Windows, and other terminals than tmux. The kit records the
  output of the program, not what tmux sends to an outer terminal.
- A busy turn with a background command, a question of the model, and
  other dialog kinds than `permission`.
