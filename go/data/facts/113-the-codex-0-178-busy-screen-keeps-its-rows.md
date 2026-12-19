# 113. The Codex 0.178.0 busy screen keeps its rows

## Measured

2026-12-19 (UTC), Codex CLI 0.178.0, with Codex CLI 0.175.0 for
comparison (npm `@openai/codex`, the binary `x86_64-unknown-linux-musl`),
on Linux (Debian 13, x86_64), in a private tmux server, 120 x 40. The
agent kit 0.31.0 ran with the home mode `fixture` (a throwaway `HOME`, no
login, the fake model of the kit), as in fact 112. The kit steps of the
Codex set d of `.github/workflows/scenarios.yml`, on tmux. One run for
each version. Then, in the same runs, a test session with
`kit session start`, `kit session key t48 C-c` and `kit session screen`.
Measured on: real machine.

## What was measured

1. The busy screen of `interrupt-codex@tmux` on 0.178.0 had these rows
   from the bottom up: the footer `← for agents · ? for shortcuts` with
   `⚠ 1 warning · f2 to view` at the right, the status row `<model>
   default · <folder> · <thread title>`, a rule of `─`, the box
   `› Ask Codex to do anything`, a rule of `─`, then
   `• Working (1s • esc to interrupt)` and the prompt. The 0.175.0 busy
   screen of the same step had the same rows. The busy screen of 0.177.4
   in the corpus (`codex/busy-interrupt-linux-v0-177-4`, home real) also
   had them.
2. The idle screens after a turn had the same rows on both versions, with
   `Worked for <1s • <time>` under the reply.
3. Thus the change "#67313 Show persistent turn status and let Tab steer
   in the TUI" of 0.178.0 (finding 39 of `docs/release-drift.md`) added
   no row to these screens. The busy rule of fact 020 (`esc to
   interrupt` above the box) still matched.
4. One difference: 0.178.0 did not show the welcome text "To get started,
   describe a task or try one of these commands:" and its five command
   lines under the header box. 0.175.0 showed it on 6 of its 7 corpus
   screens. The seventh, `codex/idle-new-chat-linux-v0-175-0`, is the
   splash screen with `loading` and the logo, and shows no welcome text.
   5 of the 7 0.177.4 screens of the corpus show the welcome text too.
5. The status row named a different default model on each version, with
   no `model` line in the config.
6. No step showed the folder trust dialog, on both versions, in new work
   folders. The step files hold no "Trust" text.
7. Ctrl+C on the empty idle box, at the first start in a new work folder,
   ended Codex on both versions. tmux showed `Pane is dead (status 0,
   ...)`. One key press was enough.

## Mechanism

Not known for the welcome text. The fixture home has no history and no
login, so the welcome text can depend on more than the version.

## Incident

None recorded.

## Screens

`codex/busy-interrupt-linux-v0-178-0`, `codex/idle-interrupt-linux-v0-178-0`,
`codex/idle-new-chat-linux-v0-178-0`, `codex/idle-permission-linux-v0-178-0`,
`codex/idle-resume-linux-v0-178-0`, and for the comparison
`codex/busy-interrupt-linux-v0-175-0`.

## Not measured

- Tab while a turn works. On Linux and macOS, the kit sends a prompt with
  Enter, and no step sends Tab during a turn. Thus the steer part of
  #67313 is not measured.
- A real login and a real model. With a real model, the status row and
  the title can differ.
- Ctrl+C on the folder trust dialog (finding 48): the dialog did not
  show in the fixture home.
- Why the trust dialog did not show.
- macOS, Windows, the pty backend, and a pane narrower than 120 columns.
- Styled captures: a plain capture does not show a dim or a colored row.
