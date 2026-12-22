# Release drift, 2026-12-17

> **Caution: nothing in this file is measured.** Each finding is a line from
> a release note or a changelog. A line tells what a vendor says it changed.
> It does not tell what a screen, a file or a process shows now. Measure a
> finding before you change a fact, and write the result as a new fact.

This file compares three versions for each agent, as of 2026-12-17: the
newest version that a fact in `facts/` names, the newest version that a
file in `corpus/` names, and the newest version that the vendor released.
Then it lists the changelog lines that can make a fact or a screen stale,
in order of impact. The findings 1 to 22 come from the file of
2026-11-18. The findings 23 to 32 come from the file of 2026-11-21. The
findings 33 to 55 are new on 2026-12-17. The files of 2026-11-04 and
2026-11-21 are in the git history.

## Versions

`python3 -I tools/version-drift.py` prints a table of the corpus versions
and the newest releases of today, for each agent of the corpus. The table
below is from 2026-12-17.

"Newest in facts" is the highest version that a fact names for that agent.
"Newest in corpus" is the highest `agent_version` or `version` in
`corpus/<agent>/` on this branch, with the kit screens of pull request
#251. "Newest released" is the npm `latest` tag, or the newest GitHub
release that is not marked as a pre-release. A pre-release is in
parentheses. This review read the versions on 2026-12-17.

| Agent | Newest in facts | Newest in corpus | Newest released | Source of the release |
|---|---|---|---|---|
| Claude Code | 2.1.345 (fact 097) | 2.1.346 | 2.1.351 (npm `stable` tag: 2.1.345) | npm `@anthropic-ai/claude-code` |
| Codex CLI | 0.177.1 (fact 098) | 0.177.4 | 0.178.0 (0.180.0-alpha.2) | npm `@openai/codex`, GitHub `openai/codex` |
| Antigravity CLI (agy) | 1.5.25 (facts 099-103) | 1.5.30 | 1.5.32 | GitHub `google-antigravity/antigravity-cli` |
| Cursor CLI | 2026.11.11-b912975 (fact 093) | 2026.12.10-bbb5732 | 2026.12.15-99da7c2 | the URL in `https://cursor.com/install` |
| Gemini CLI | 0.68.0 (fact 090) | 0.73.0 | 0.74.0 (0.75.0-preview.0) | npm `@google/gemini-cli` |
| GitHub Copilot CLI | 1.0.105 (facts 030, 047, 050-052) | 1.0.105 | 1.0.128 (1.0.129-2) | npm `@github/copilot` |
| opencode 1 | 1.19.5 (facts 029, 047, 051, 052, 063) | 1.19.5 | 1.19.6 | npm `opencode-ai` |
| opencode 2 | 2.2.5 (facts 063, 086) | 2.2.5 | 2.5.1 | npm `@opencode/cli` |

No agent has the newest release in the corpus. Claude Code is 5
releases behind, Codex CLI is 1 release behind, agy is 2 releases
behind, and Gemini CLI is 1 release behind. The install script of the
Cursor CLI names a newer build than the corpus. The facts
of Claude Code, Codex CLI and agy are now close to the corpus. The facts
of the Cursor CLI and Gemini CLI are older than the corpus. Copilot CLI is
23 releases behind, and its corpus screens come only from the first
start. opencode 1 is 1 release behind. opencode 2 is 14 releases behind.

The Gemini CLI screen of 0.73.0 comes from one kit step only. The commit
of pull request #251 says that the Gemini API key was not valid on Linux.
It also says that the Claude Code login had ended on both laptops. The
failed steps are not in the corpus.

For the Cursor CLI, the version is the download URL in the install script.
The Cursor CLI has no public release notes on GitHub. On 2026-12-17, the
Cursor changelog at <https://cursor.com/changelog> had no entry about the
CLI after 2026-11-19. Finding 33 tells what the release sources say about
Grok Build.

## How the quotes were checked

For the findings 1 to 22, the quotes were downloaded on 2026-11-18 from
these sources:

- Claude Code: `CHANGELOG.md` on the `main` branch of
  `anthropics/claude-code`. The sections 2.1.320 to 2.1.327 were read.
- Codex CLI: the GitHub releases `rust-v0.169.1` and `rust-v0.170.0`.
- agy: the GitHub releases `1.5.10` and `1.5.11`.
- Copilot CLI: the GitHub releases `v1.0.106` to `v1.0.114`.
- Gemini CLI: the GitHub release `v0.69.0-preview.0`.
- opencode: the GitHub releases `v1.19.6`, `v2.2.6`, `v2.2.7`, `v2.3.0`,
  `v2.3.1` and `v2.3.2` of `anomalyco/opencode`.

For the findings 23 to 32, the quotes were downloaded on 2026-11-21 from
these sources:

- Claude Code: `CHANGELOG.md` on the `main` branch of
  `anthropics/claude-code`. The sections 2.1.328 to 2.1.330 were read.
- Codex CLI: the GitHub release `rust-v0.171.0`.
- agy: the GitHub releases `1.5.12`, `1.5.13` and `1.5.14`.
- Gemini CLI: the GitHub releases `v0.69.0` and `v0.70.0`.

For the findings 33 to 55, this review downloaded the quotes on 2026-12-17
from these sources:

- Claude Code: `CHANGELOG.md` on the `main` branch of
  `anthropics/claude-code`. This review read the sections 2.1.331 to
  2.1.351 with a web fetch tool. The tool gave excerpts of 125 characters or
  fewer. A quote that ends in `[...]` can be longer in the source.
- Codex CLI: the GitHub releases `rust-v0.172.0` to `rust-v0.178.0`.
- agy: the GitHub releases `1.5.15` to `1.5.32`.
- Cursor CLI: the install script `https://cursor.com/install`, and the
  pages <https://cursor.com/changelog> and <https://cursor.com/cli>.
- Gemini CLI: the GitHub releases `v0.71.0` to `v0.74.0`.
- Copilot CLI: `changelog.md` on the `main` branch of
  `github/copilot-cli`, the sections 1.0.115 to 1.0.128, with a web fetch
  tool. The quotes are excerpts of 125 characters or fewer.
- opencode 2: the GitHub releases `v2.4.0` to `v2.5.1` of
  `anomalyco/opencode`.

A keyword search selected the lines. The search words were about screens,
dialogs, hooks, sessions, processes, files and terminal status. A line
that the search did not find can also make a fact stale.

## Findings, in order of impact

"High" means that a finding can change a screen in `corpus/` or a signal
that aw or tg-bridge reads now. "Medium" means that it can change a fact
that no tool reads yet, or a signal in a mode that the tools do not use.
"Low" means that a fact can need one more line.

### 1. Claude Code permission dialogs stop at No (high)

- Version: 2.1.327.
- Line: "Changed the arrow keys on most permission prompts to stop at No
  instead of wrapping around; a number past the last answer moves to No"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 004, 033, 074. A tool that sends a digit past the last
  option now selects No.
- Measurement: the kit step `permission-bash` with each digit from 1 to 9.
  Record the selected option.

### 2. Claude Code reads Esc on a new permission dialog (high)

- Version: 2.1.327.
- Line: "Fixed Esc being ignored on a permission prompt that had just
  appeared"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 074. An early Esc can now close the dialog.
- Measurement: send Esc 0 ms, 100 ms and 500 ms after the first frame of
  the dialog. Capture the screen after each key.

### 3. Copilot CLI sends the program status to the terminal (high)

- Version: 1.0.106 (stable). The 2026-11-04 file had this line only in a
  pre-release.
- Line: "Interactive CLI reports program status to supporting terminals,
  including when attention is needed."
- Source: <https://github.com/github/copilot-cli/releases/tag/v1.0.106>
- Facts at risk: 030. A new escape sequence can be a busy and wait signal
  that does not come from the screen text.
- Measurement: run `scenarios/first-run.sh copilot copilot` on 1.0.114 and
  keep the raw pane bytes. Search them for OSC 9;4 and OSC 7501.

### 4. Copilot CLI shows no startup tips (high)

- Version: 1.0.106 (stable).
- Line: "New sessions no longer show startup tips under the header."
- Source: <https://github.com/github/copilot-cli/releases/tag/v1.0.106>
- Facts at risk: 030, 052, and the Copilot first screens in `corpus/`.
- Measurement: the scenarios workflow, job `first-run`. Compare the screen
  after 20 s with the corpus screen.

### 5. Claude Code redraws less in tmux 3.7 (high)

- Version: 2.1.326.
- Line: "Fixed typing and spinners redrawing the whole pane in tmux 3.7"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: none by name. A reader that reads the raw pane output
  in tmux 3.7 gets fewer full frames.
- Measurement: record the pane output with `pipe-pane` in tmux 3.7 during
  a busy turn. Count the full redraws.

### 6. Claude Code OSC 7501 status for dialogs and background work (high)

- Version: 2.1.326.
- Lines: "Fixed terminals that support the Program Status Protocol (OSC
  7501) not seeing Claude Code as waiting on you while the folder trust
  prompt is open (anthropics/claude-code#105801)" and "Improved Program
  Status Protocol (OSC 7501) reports: background commands, monitors and
  MCP tasks are listed, and a session waiting on them shows as working
  instead of done"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: none. No fact records OSC 7501 yet. It is a busy and wait
  signal that does not come from the screen text.
- Measurement: keep the raw pane bytes of the kit steps `first-run`,
  `permission-bash` and `interrupt`. Search them for OSC 7501.

### 7. agy OSC 7501 status for background work (medium)

- Version: 1.5.10.
- Line: "Fixed OSC 7501 terminal status showing the session as done while
  the agent was paused waiting for background subagents or tasks to
  finish; [...]"
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.10>
- Facts at risk: 028. The turn signals can now include a terminal status.
- Measurement: keep the raw pane bytes of the agy kit steps and search them
  for OSC 7501.

### 8. Claude Code folder trust under a trusted parent (medium)

- Version: 2.1.326.
- Line: "Fixed Up then Enter answering Yes at the folder trust prompt shown
  under an already trusted parent folder"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 010.
- Measurement: start Claude Code in a new folder under a trusted folder.
  Capture the trust dialog, then send Up and Enter.

### 9. Claude Code agent rows under the box (medium)

- Version: 2.1.326.
- Line: "Fixed the agent rows under the prompt showing an agent as busy
  after its turn ended: the row now says what it is waiting on, and
  `/tasks` names the subagent behind each background command"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: none by name. A reader that reads the rows under the box
  as busy can now get a wait text.
- Measurement: start a background subagent and capture the idle screen.

### 10. Claude Code `esc to interrupt` after a paste (medium)

- Version: 2.1.326.
- Line: "Fixed the "paste again to expand" hint hiding the mode and "esc
  to interrupt" after a paste was sent or deleted"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: none by name. A busy reader that looks for
  `esc to interrupt` now finds it after a paste.
- Measurement: paste a long text, send it, and capture the busy screen.

### 11. agy blocks `~/.config` in the terminal sandbox (medium)

- Version: 1.5.10.
- Line: "Changed the terminal sandbox to block sandboxed commands from
  reading `~/.config` (or your `XDG_CONFIG_HOME`) and, on Windows,
  `AppData\Roaming` by default, [...]"
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.10>
- Facts at risk: 085. A hook or a command that reads `~/.config` can fail.
- Measurement: the agy permission steps of the kit. Run a command that
  reads a file in `~/.config`.

### 12. agy `acp` stops subagents on cancel (medium)

- Version: 1.5.10.
- Line: "Fixed `agy acp` leaving a session's subagents and background
  tasks, such as dev servers, running after the editor canceled a prompt
  or closed the session, [...]"
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.10>
- Facts at risk: 089, 092 (the process tree and the open files).
- Measurement: start `agy acp` from a pipe, cancel a prompt, and record the
  process tree.

### 13. Copilot CLI marks a resumed session as in use (medium)

- Version: 1.0.110.
- Line: "A session reopened with `copilot --resume` is marked in use as
  soon as it opens, so `copilot -p --resume` and a second window no longer
  write into it while it sits idle"
- Source: <https://github.com/github/copilot-cli/releases/tag/v1.0.110>
- Facts at risk: 050 (the state folders of Copilot).
- Measurement: resume a session and list the files in `~/.copilot`.

### 14. Copilot CLI permission dialogs in short terminals (medium)

- Version: 1.0.112.
- Line: "Tool permission prompts keep their title and selected answer
  visible in short terminals, with PgUp/PgDn to scroll command or file
  details"
- Source: <https://github.com/github/copilot-cli/releases/tag/v1.0.112>
- Facts at risk: none. The corpus has no Copilot permission screen.
- Measurement: none until the kit has a Copilot permission step.

### 15. Copilot CLI moves the XDG folder into `~/.copilot` (medium)

- Version: 1.0.106 (stable).
- Line: "The move of an older `$XDG_CONFIG_HOME/.copilot` directory into
  `~/.copilot` now also brings over your MCP servers, language servers,
  saved folder permissions, personal instructions, custom agents and
  skills, [...]"
- Source: <https://github.com/github/copilot-cli/releases/tag/v1.0.106>
- Facts at risk: 050.
- Measurement: the scenario `first-run` with `XDG_CONFIG_HOME` set in the
  throwaway folder.

### 16. opencode 2 shows a short transcript (medium)

- Version: 2.3.0.
- Line: "Transcript verbosity now defaults to `low`, which summarizes each
  run of tools and thoughts into one activity row. [...]"
- Source: <https://github.com/anomalyco/opencode/releases/tag/v2.3.0>
- Facts at risk: 086, and the opencode 2 screens in `corpus/`. A tool call
  can show as one row.
- Measurement: the kit set b of the scenarios workflow. Compare the screens
  with the 2.2.5 screens.

### 17. opencode 2 subagents run in the background (medium)

- Version: 2.3.0.
- Line: "Subagents now always run in the background, return their session
  ID immediately, and report results to their parent whenever they become
  idle."
- Source: <https://github.com/anomalyco/opencode/releases/tag/v2.3.0>
- Facts at risk: 063. An idle parent can have a busy child session.
- Measurement: start a subagent and record the service process and the
  session list.

### 18. opencode 2 shell commands leave no zombie (low)

- Version: 2.3.2.
- Line: "Fixed finished shell commands leaving zombie processes under
  `opencode-pty`. [...]"
- Source: <https://github.com/anomalyco/opencode/releases/tag/v2.3.2>
- Facts at risk: 063. The process tree has fewer children.
- Measurement: run a shell command and record the process tree.

### 19. Codex CLI status lines in unfocused panes (low)

- Version: 0.170.0.
- Line: "#61141 Preserve multiline status lines in unfocused chat panes"
- Source: <https://github.com/openai/codex/releases/tag/rust-v0.170.0>
- Facts at risk: 020. The screen shape can change in a pane without
  focus.
- Measurement: the kit set d of the scenarios workflow. Compare the screens
  with the 0.169.0 screens.

### 20. Codex CLI keeps sandbox rules in permission updates (low)

- Version: 0.170.0.
- Line: "Fixed permission updates and child threads losing existing sandbox
  restrictions. (#60936, #61134)"
- Source: <https://github.com/openai/codex/releases/tag/rust-v0.170.0>
- Facts at risk: 036. The approval dialog can open for other actions.
- Measurement: the Codex permission steps of the kit.

### 21. Claude Code `claude -p` on a terminal (low)

- Version: 2.1.325. Fact 087 measured 2.1.319.
- Line: "Fixed `claude -p` text output on a terminal passing control
  sequences other than text styling; pipes and files are unchanged"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: none. Fact 087 uses stream-json on a pipe.
- Measurement: none needed now.

### 22. Gemini CLI folder trust in the macOS sandbox (low)

- Version: 0.69.0-preview.0 (pre-release). On 2026-11-21, the line is
  also in the stable release `v0.69.0`.
- Line: "fix(cli): resolve folder trust before entering the macOS Seatbelt
  sandbox"
- Source: <https://github.com/google-gemini/gemini-cli/releases/tag/v0.69.0-preview.0>
- Facts at risk: 090 on macOS.
- Measurement: run the kit set e on macOS with 0.69.0 or newer.

### 23. Claude Code Esc and Alt at a permission dialog (high)

- Version: 2.1.328.
- Line: "Fixed Esc often being lost at a permission prompt or question
  when you typed straight after it; in terminals that send Alt as Esc and
  a key, an unused Alt or Option key now declines there"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 004, 033, 074. A tool that sends Esc and then a key can
  now decline the dialog.
- Measurement: the kit step `permission-bash`, with Esc and a key sent
  together. Record whether the dialog closes with No.

### 24. agy Esc just after a message (high)

- Version: 1.5.14.
- Line: "Fixed pressing `Esc` right after submitting a message [...]
  canceling in that window now aborts the send and shows `Message not
  sent: canceled before it was sent`."
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.14>
- Facts at risk: the interrupt screens of agy in `corpus/agy/`. The
  screen after an early Esc can show a new line.
- Measurement: the kit step `interrupt-agy` with Esc sent at once after
  the prompt. Save the screen.

### 25. agy keeps `Interrupted` after Esc (high)

- Version: 1.5.14.
- Line: "Fixed pressing `Esc` to cancel a turn while it is still tearing
  down clearing the `Interrupted` status hint [...] the `Interrupted` hint
  now stays visible and follow-up messages queue until cancellation
  finishes."
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.14>
- Facts at risk: the idle rule of agy after an interrupt. The idle screen
  can now hold `Interrupted`.
- Measurement: the kit step `interrupt-agy`. Compare the screen "after
  Escape" with the screen of 1.5.11.

### 26. Codex CLI TUI workspace on by default (high)

- Version: 0.171.0.
- Line: "Enabled the TUI workspace by default, with searchable document
  previews, image previews, and subagent transcripts alongside the main
  conversation."
- Source: <https://github.com/openai/codex/releases/tag/rust-v0.171.0>
- Facts at risk: the Codex CLI screen rules. The layout of the screen can
  change when a preview or a subagent transcript opens.
- Measurement: the kit steps of Codex CLI with a subagent. The screens of
  0.171.0 in `corpus/codex/` do not show the workspace.

### 27. Claude Code one count for background work (medium)

- Version: 2.1.329.
- Line: "Changed the `/tasks` header and the footer's background count to
  one number covering shells, monitors, MCP calls, agents, workflows and
  scheduled tasks"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: a reader of the footer, for example `← 1 agent` in the
  Linux screens of 2.1.330. The number can now count more than agents.
- Measurement: a session with a background shell and no agent. Record
  the footer.

### 28. Claude Code `monitor` in Stop hooks (medium)

- Version: 2.1.329.
- Line: "Changed Stop and SubagentStop hooks to list a Monitor's script as
  `monitor`, not `shell`, in `background_tasks`"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 024 and 031, which name `background_tasks`.
- Measurement: a Stop hook with a Monitor running. Record the payload.

### 29. Claude Code trust dialog names the hooks (medium)

- Version: 2.1.329.
- Line: "Added a trust dialog warning that says where a folder's hooks are
  declared"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: the trust screens of Claude Code in `corpus/claude/`.
  The dialog can have a new line when a folder has hooks.
- Measurement: the kit step `first-run-claude` in a folder with a hook.

### 30. agy reads outside the workspace in Auto mode (medium)

- Version: 1.5.14.
- Line: "Changed Auto mode (the default `Agent Mode`) to allow reading
  files outside the workspace without asking for approval [...] Writing or
  editing files outside the workspace still asks for approval"
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.14>
- Facts at risk: 085. By default, a read outside the workspace now shows
  no dialog in Auto mode. An `ask` rule or another restriction of the
  release note can still give a dialog.
- Measurement: a kit step that reads a file outside the work folder in
  Auto mode.

### 31. agy stops the process group of a hook (medium)

- Version: 1.5.14.
- Line: "Fixed command hooks in `hooks.json` on Linux and macOS leaving
  child processes running in the background after a hook times out or is
  canceled; stopping a hook now terminates its entire process group."
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.14>
- Facts at risk: none known. A process tree of agy can now lose the
  children of a hook sooner.
- Measurement: none needed now.

### 32. Codex CLI keeps an approval of a newer turn (low)

- Version: 0.171.0.
- Line: "Prevented late completion events from cancelling approvals for a
  newer turn."
- Source: <https://github.com/openai/codex/releases/tag/rust-v0.171.0>
- Facts at risk: none known. A permission dialog of Codex CLI can stay on
  the screen in more cases.
- Measurement: none needed now.

### 33. The Cursor CLI and Grok Build (high)

- Version: 2026.12.15-99da7c2 (the install script).
- Lines: the install script of 2026-12-17 writes no release note. It
  looks for a file `grok-switch.json` in `CURSOR_CONFIG_DIR`, in
  `$XDG_CONFIG_HOME/cursor` or in `~/.cursor`. When the file is there, it
  runs `cursor-agent --version`, with the comment "A record left behind
  is ended by the next cursor-agent start." The pages
  <https://cursor.com/changelog> and <https://cursor.com/cli> show the
  banner "Cursor is now Grok Build". No changelog entry says that the CLI
  is now Grok Build.
- Source: <https://cursor.com/install>, <https://cursor.com/changelog>
- Facts at risk: 078, 081, 091, 093, 094, and the Cursor screens in
  `corpus/cursor/`. The commit of pull request #251 says that on macOS
  the command `cursor-agent` started Grok Build 2.0.21, and that its trust
  dialog stopped each kit step. That is a note of a kit run, not a fact.
- Measurement: install 2026.12.15-99da7c2 in a throwaway home, with and
  without a `grok-switch.json` file. Record the program that `agent` and
  `cursor-agent` start, its version and its first screen.

### 34. Claude Code permission dialogs have new words (high)

- Version: 2.1.337.
- Line: "Improved the spacing and wording of permission prompts: shorter
  for shell commands and plan mode, with the command set apart [...]"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 004, 033, 074, and the permission screens of Claude Code
  in `corpus/claude/`.
- Measurement: the kit step `permission-claude` on 2.1.351 shows the
  file write dialog. Compare it with the corpus screen. The kit has no
  step for the shell command dialog, so that dialog needs a new step.

### 35. Claude Code dialogs wait for an unsent message (high)

- Version: 2.1.339.
- Line: "Changed permission prompts and questions to wait while you have
  an unsent message"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 004, 074. A tool that types text and then waits for a
  dialog can see no dialog.
- Measurement: type text in the box during a busy turn that gives a
  permission dialog. Capture the screen before and after Enter.

### 36. Claude Code spinner words are a mod (high)

- Version: 2.1.333.
- Line: "Changed the spinner and turn-end words into a built-in mod you
  can turn off in `/plugin`"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: the busy and idle rules of Claude Code. When a user turns
  off the mod, the busy screen can have no spinner words.
- Measurement: capture a busy screen with the mod on and with the mod off.

### 37. Codex CLI approvals go to the user by default (high)

- Version: 0.176.0.
- Line: "Approval requests now go directly to you by default. Automatic
  review remains available through `approvals_reviewer`. (#66480)"
- Source: <https://github.com/openai/codex/releases/tag/rust-v0.176.0>
- Facts at risk: 036, 088. Version 0.175.0 had "#65236 Default eligible
  OpenAI sessions to automatic approval review". On 0.175.0, an eligible
  account can get no approval dialog.
- Measurement: the Codex permission steps of the kit on 0.175.0 and
  0.178.0.
- Measured on 2026-12-19 with the fake model of the kit (fact 112): no
  change. Both versions gave the same dialogs. A custom provider is not an
  eligible OpenAI session, so the run did not test the change.

### 38. Codex CLI reports startup dialogs as terminal status (high)

- Version: 0.174.0.
- Line: "#64384 Report pending startup dialogs through terminal program
  status"
- Source: <https://github.com/openai/codex/releases/tag/rust-v0.174.0>
- Facts at risk: none by name. The trust dialog and the update dialog
  (fact 083) can now give a wait signal that does not come from the
  screen text.
- Measurement: keep the raw pane bytes of the Codex first start. Search
  them for OSC 9;4 and OSC 7501.
- Measured on 2026-12-19 with the fake model of the kit (fact 111): no
  OSC 9;4. Codex sends OSC 7501 states. No startup dialog showed, so the
  run did not test the change.

### 39. Codex CLI shows a persistent turn status (high)

- Version: 0.178.0.
- Line: "#67313 Show persistent turn status and let Tab steer in the TUI"
- Source: <https://github.com/openai/codex/releases/tag/rust-v0.178.0>
- Facts at risk: 020, 076. The busy screen can have a new status row, and
  Tab can send a steer message.
- Measurement: the kit set d on 0.178.0. Compare the busy screens with
  the 0.177.4 screens.
- Measured on 2026-12-19 with the fake model of the kit (fact 113): the
  busy screen has no new row. Tab was not measured.

### 40. agy Esc leaves other modes before an interrupt (high)

- Version: 1.5.32.
- Line: "Changed `Esc` handling so pressing `Esc` exits `!` shell mode or
  focused active items before interrupting a running turn."
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.32>
- Facts at risk: 103 and the interrupt screens of agy in `corpus/agy/`.
  One Esc can now leave a focused item and not stop the turn.
- Measurement: the kit step `interrupt-agy` on 1.5.32 sends one Esc to a
  turn with no `!` shell mode and no focused item. It shows whether one
  Esc still stops that turn. The `!` shell mode and a focused item need a
  new step that records the screen after each Esc.

### 41. opencode 2 has new TUI designs by default (high)

- Version: 2.4.0.
- Line: "The new TUI designs are on by default, and the theme named
  `opencode` is the new theme. The previous default is available as
  `opencode-classic`, [...]"
- Source: <https://github.com/anomalyco/opencode/releases/tag/v2.4.0>
- Facts at risk: 086, and the opencode 2 screens in `corpus/opencode2/`.
- Measurement: the kit set b on 2.5.1. Compare the screens with the 2.2.5
  screens.

### 42. agy sends OSC 9;4 when a session needs attention (medium)

- Version: 1.5.28.
- Line: "Added OSC 9;4 terminal progress bar indicators in supported
  terminals when a session needs attention (override with
  `AGY_CLI_OSC94=on|off`)."
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.28>
- Facts at risk: none by name. It is a wait signal that does not come
  from the screen text.
- Measurement: keep the raw pane bytes of the agy permission steps.
  Search them for OSC 9;4.

### 43. agy hook `ask` gives a one-time dialog (medium)

- Version: 1.5.27.
- Line: "Fixed `PreToolUse` hooks in `hooks.json` returning `ask`,
  `force_ask`, `deny_unless_prior_grant`, or `deny` being silently allowed
  on tools without static permission resources; those calls now prompt for
  a one-time approval in interactive sessions and are denied in headless
  (`-p`) or autonomous runs."
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.27>
- Facts at risk: 100, 101. Both measured 1.5.25.
- Measurement: the agy hook contract tests on 1.5.32, with a hook that
  returns `ask`.

### 44. agy hook output with no decision allows the tool (medium)

- Version: 1.5.30.
- Line: "Fixed `PreToolUse` hooks in `hooks.json` that exit `0` with JSON
  omitting `decision` (such as `{}` or a payload setting only `overwrite`
  or `reason`) denying the tool call instead of defaulting to `"allow"`
  with normal permission checks, [...]"
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.30>
- Facts at risk: 101, 103. A recorder hook that prints `{}` no longer
  denies the tool.
- Measurement: the agy hook contract tests on 1.5.32, with a hook that
  prints `{}`.

### 45. agy stops at once on a hard quota error (medium)

- Versions: 1.5.28 and 1.5.32.
- Lines: "Fixed non-retryable quota-exceeded responses
  (`NON_RETRYABLE_QUOTA_EXCEEDED`) being repeatedly retried as transient
  rate limits instead of failing immediately." (1.5.28) and "Fixed quota
  error classification to treat `third-party quota reached` responses as
  hard quota exhaustion instead of transient rate limits even when
  structured error metadata is absent." (1.5.32)
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.28>,
  <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.32>
- Facts at risk: 099. The screen after a 429 can now show other text
  after fewer retries.
- Measurement: the 429 scenario of fact 099 sends `rate_limit_exceeded`,
  so it cannot test these two fixes. The fake model needs one answer for
  each quoted quota case. Then run each answer on 1.5.32.

### 46. Claude Code hooks get the model (medium)

- Version: 2.1.345.
- Line: "Added `model` and `context_window.context_window_size` to what
  tool, permission and Stop hooks receive"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 024, 031. The hook payloads have new keys.
- Measurement: a Stop hook and a PreToolUse hook that write their input.
  Record the keys.

### 47. Claude Code Stop hooks get the reply of the current turn (medium)

- Version: 2.1.339.
- Line: "Fixed Stop hooks receiving an earlier turn's reply in
  `last_assistant_message`"
- Source: <https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md>
- Facts at risk: 024, 031, if they name `last_assistant_message`.
- Measurement: two turns with a Stop hook. Compare the value with the
  reply of each turn.

### 48. Codex CLI Ctrl+C quits the trust dialog (medium)

- Version: 0.174.0.
- Line: "#64629 Make Ctrl+C quit the startup folder trust prompt"
- Source: <https://github.com/openai/codex/releases/tag/rust-v0.174.0>
- Facts at risk: 020, 029, and the Codex trust screens in
  `corpus/codex/`. A tool that sends Ctrl+C on the trust dialog now ends
  the process.
- Measurement: send Ctrl+C on the trust dialog of 0.178.0. Record the exit
  code and the screen.
- Not measured on 2026-12-19: the trust dialog did not show in the
  fixture home (fact 113).

### 49. opencode 2 keeps the permission request on the screen (medium)

- Version: 2.4.5.
- Line: "Long permission lists scroll, and a new permission request no
  longer replaces the one on screen."
- Source: <https://github.com/anomalyco/opencode/releases/tag/v2.4.5>
- Facts at risk: 086.
- Measurement: two tool calls that give two permission requests. Capture
  the screen after each request.

### 50. Copilot CLI hides the Ctrl+C hint for background shells (medium)

- Version: 1.0.123.
- Line: "Hide the misleading Ctrl+C interrupt hint when Copilot is only
  waiting for background shells."
- Source: <https://github.com/github/copilot-cli/blob/main/changelog.md>
- Facts at risk: none by name. A busy reader that looks for the Ctrl+C
  hint finds no hint while a background shell runs.
- Measurement: none until the kit has a Copilot busy step.

### 51. Copilot CLI and the Program Resume Protocol (low)

- Version: 1.0.119.
- Line: "Automatically resume saved local Copilot CLI sessions when a
  terminal that supports the Program Resume Protocol (OSC 7577) [...]"
- Source: <https://github.com/github/copilot-cli/blob/main/changelog.md>
- Facts at risk: 050. A new escape sequence can be in the raw pane bytes.
- Measurement: keep the raw pane bytes of the Copilot first start. Search
  them for OSC 7577.

### 52. Copilot CLI permission dialogs in short terminals (low)

- Version: 1.0.122.
- Line: "On short terminals, permission prompts show how many lines are
  hidden and require scrolling to the end before approving."
- Source: <https://github.com/github/copilot-cli/blob/main/changelog.md>
- Facts at risk: none. The corpus has no Copilot permission screen. A tool
  that sends a key to approve can need to scroll first.
- Measurement: none until the kit has a Copilot permission step.

### 53. Gemini CLI checks more shell wrappers (low)

- Version: 0.73.0.
- Line: "fix(core): inspect shell wrapper variants for command
  substitution and policy checks"
- Source: <https://github.com/google-gemini/gemini-cli/releases/tag/v0.73.0>
- Facts at risk: 090. A shell command in a wrapper can now give a dialog.
- Measurement: the kit set e on 0.74.0, with a command in `bash -c`.

### 54. Gemini CLI resumes the last active session (low)

- Version: 0.72.0.
- Line: "fix(cli): resume most recently active session instead of most
  recently started"
- Source: <https://github.com/google-gemini/gemini-cli/releases/tag/v0.72.0>
- Facts at risk: none known. A tool that resumes the latest session can
  get another session.
- Measurement: none needed now.

### 55. agy writes canceled steps to the transcript (low)

- Version: 1.5.22.
- Line: "Fixed canceled and interrupted steps being omitted from
  `transcript.jsonl` and `transcript_full.jsonl` conversation logs."
- Source: <https://github.com/google-antigravity/antigravity-cli/releases/tag/1.5.22>
- Facts at risk: none known. Fact 101 names `transcript_full.jsonl` and
  measured 1.5.25, after this change.
- Measurement: none needed now.

## Not covered

- This review did not check the findings 1 to 32 again on 2026-12-17.
- This review read the Claude Code sections 2.1.338 and 2.1.339 only in
  part, because the web fetch tool cut the text. The npm `stable` tag of Claude
  Code is 2.1.345. The table gives the `latest` tag.
- The Copilot CLI quotes come from `changelog.md`, not from the GitHub
  releases. This review read the section 1.0.115 only in part.
- The Codex CLI releases 0.176.1, 0.177.1, 0.177.3 and 0.177.4 had no
  line that the keyword search found. This review did not read their
  compare pages.
- This review read the Cursor CLI install script and pages. It did not
  run the program that the script installs.
- opencode 1 has no release after 1.19.6. The findings 33 to 55 have no
  line about opencode 1.
- Codex CLI 0.169.1 has no release notes. Its compare page was not read.
- The agents in groups b, c and d of the first-run job were not checked.
  The newest release of each one was not read.
- Pre-releases are listed only when the change can change a screen or a
  file. A pre-release can change again before it becomes `latest`.
- The findings of the 2026-11-04 file that are not repeated here were not
  measured again. Read that file in the git history.
