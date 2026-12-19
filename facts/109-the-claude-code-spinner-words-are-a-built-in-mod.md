# 109. The Claude Code spinner words are a built-in mod

## Measured

2026-12-19 (UTC), Claude Code 2.1.353, on Linux (Debian 13, x64). The kit
steps `interrupt-claude@tmux` and `interrupt-claude-no-verbs@tmux` ran in
one run with the home mode `fixture`: a throwaway `HOME`, a private tmux
server (120 x 40) and the fake model of the kit
(`probes/agent/fake-model.py`). No real model ran. Each step ended with
`ok`. The same day, a session with `kit session` commands, the same
version and the same home mode read the `/plugin` menu. Its records are
in `fixtures/claude-drift-2-1-353/` (session 2 of README.md there).
Measured on: real machine.

## Method

1. In a session, `/plugin` opened the plugin menu. The tab `Built-in`
   listed the built-in mods. Space on `Spinner verbs` turned it off, and
   the file `$CLAUDE_CONFIG_DIR/settings.json` was kept before and after.
   Then Esc closed the menu, and the prompt of item 2 made the session
   busy.
2. The step `interrupt-claude` sent `Count from 1 to 2000, with one number
   on each line.`. The fake model holds such a turn busy. The step kept
   the busy screen.
3. The step `interrupt-claude-no-verbs` did the same with the argument
   `--settings {"enabledPlugins":{"cc-plugin-verbs@builtin":false}}`.

## What was measured

1. The tab `Built-in` (record `plugin-builtin.screen`) had the group
   `Interface` with these rows, each with
   `✔` (on): `Example prompts` (The example in an empty prompt),
   `Spinner tips` (The tip line under the spinner), `Spinner verbs` (The
   words beside the spinner), `Tab title mark` (The busy mark in the tab
   title) and `Terminal progress` (The busy bar while Claude works).
2. Space on `Spinner verbs` marked the row `will turn off`, and the menu
   showed `Changes apply when you close this menu` (record
   `plugin-verbs-off.screen`). It added
   `"enabledPlugins": {"cc-plugin-verbs@builtin": false}` to
   `settings.json` at once (records `settings-before.json` and
   `settings-after.json`). On Esc, Claude Code ran `/reload-plugins`
   (record `plugin-closed.screen`).
3. With the mod on (the default), the busy line had a spinner word:
   `· Warping…` in the step. The records of fact 108 show `Elucidating…`
   with the mod on.
4. With the mod off, the busy line was `· Working…` in the step, and
   `· Working…` in the session of the method (record
   `busy-verbs-off-from-plugin.screen`).
5. In both steps, the footer was `⏸ manual mode on · esc to interrupt`.
   The busy regex of the kit (`esc to interrupt`) matched both screens,
   and the steps found the busy screen.
6. In the session of the method, after the mod was turned off in
   `/plugin`, the busy screen still had a tip line under the spinner
   (`⎿  Tip: ...`, record `busy-verbs-off-from-plugin.screen`).
   `Spinner tips` is a separate mod.

## Mechanism

The release notes of 2.1.333 say: "Changed the spinner and turn-end words
into a built-in mod you can turn off in `/plugin`". The mod id is
`cc-plugin-verbs@builtin`, and the setting is `enabledPlugins`. With the
mod off, the busy line keeps a fixed word. The source code was not read.

## Use

A reader that finds the busy state by a spinner word list misses the
busy screen when the mod is off. The word `Working…` and the footer text
`esc to interrupt` stay.

## Incident

None. This fact measures the finding 36 of `docs/release-drift.md`.

## Screens

- `busy-interrupt-linux-v2-1-353`: the busy screen with the mod on.
- `busy-no-verbs-linux-v2-1-353`: the busy screen with the mod off.
- The records of items 1, 2, 4 and 6 are in
  `fixtures/claude-drift-2-1-353/`.

## Not measured

- The turn-end words (for example `Brewed for 1s`) with the mod off. The
  release note names them, but no step read the idle screen after a turn
  with the mod off.
- The other built-in mods (`Spinner tips`, `Tab title mark`,
  `Terminal progress`) turned off.
- The busy footer while the box holds text (fact 108).
- A real model, the pty backend, macOS and Windows.
