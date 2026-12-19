# Task: run the kit as an agent

## Goal

One checked run folder and its archive. The kit writes them. The operator
sends the archive. You do not send it.

The operator gives you this task with one prompt:

> Read https://xsavikx.github.io/agent-signals/tasks/run-the-kit-as-an-agent.md and do the task. Ask me before each step that needs me.

You are the orchestrator. You run the kit commands, you ask the operator,
and you read the results. The kit scripts do all the measurements. When
two agents do this task on the same machine, they must run the same
commands. Then their files are comparable.

The operator can also start you with no person present. Then the prompt
holds the word "unattended" and a home mode:

> Run this command: `curl -fsSL https://xsavikx.github.io/agent-signals/kit.sh | sh -s -- --get "$(mktemp -d)"`. It prints the kit folder. Read AGENTS.md in that folder and do its task unattended, with the home mode real. First show me the pre-run checklist and wait for my answer. After that, do not ask me anything.

The website gives this prompt for Linux and macOS, and a PowerShell
prompt for Windows.

Read the sections "Unattended runs" and "Pre-run checklist" before you
start such a run.

## Words in this file

- The operator: the person who gave you the prompt.
- `DIR`: a new, empty folder for the kit. You make it in step 1.
- `kit`: the full command of the kit, from step 1. Type the full command
  each time. Each command can run in a new shell, so an alias or a shell
  function can be lost. The kit keeps all its state in files.
- A test session: a new session of an agent that the kit starts for one
  step, in a new work folder.
- The run folder: the folder that `kit start` makes. It holds the files of
  the steps and `manifest.json`.

## Inputs

- Linux or macOS: `sh` and `curl`. Windows: PowerShell 5.1 or 7.
- Network access to `xsavikx.github.io` from your shell.
- A shell tool that can run one command for 10 minutes, or that can run a
  command in the background.

## Rules

Obey each rule in each step.

1. Measure only with `kit` commands. Do not write your own commands to
   measure something. Then two runs are not comparable. This rule does not
   stop you from reading and searching the run files in step 6.
2. Ask the operator before each step that has `needs=operator`,
   `needs=login` or `needs=screen`. Ask one question at a time. Wait for
   the answer.
3. Ask the operator before you use `--home real`. Before you ask, tell the
   operator these facts: the test sessions use the real home folder and
   the real login; the test chats go into the real history; and an agent
   can write trust entries into the agent settings of the operator, for
   example `~/.claude.json` and `~/.codex/config.toml`.
4. The steps drive the test sessions with the fixed prompts and keys of
   `steps.tsv`. Send a test session only these fixed prompts. Do not give
   a test session your own text.
5. Work only in the folders of the run. Type only into a test session that
   the kit started. Never type into a session of the operator.
6. Approve only the named action of a step, one time. An example is the
   write of `agent-signals-test.txt` in the work folder of the test
   session. Ask the operator for all other actions.
7. Never open a login link, and never type a token.
8. Never copy a login file. Never read a login file, a token file, a
   settings value, a database or a transcript.
9. Never stop a process that the kit did not start. Stop the test
   sessions only with `kit session stop`. Do not use `kill`, `pkill`,
   `killall` or `Stop-Process`.
10. Never change a file in the run folder without `kit edit`. Record each
    change with `kit edit FILE REASON`.
11. Do not install a tool without a yes from the operator.
12. When a step fails two times, stop that step and tell the operator.
13. Do not post the run folder or the archive to a service. Give the
    operator the archive path.

## Unattended runs

A run is unattended when the prompt of the operator says "unattended". No
person reads your messages until the run ends. The operator gave all the
answers in the prompt. In an unattended run, these rules replace rules 2,
3, 11 and 12, and the questions of the steps:

1. Do not ask the operator a question, and do not wait for an answer.
   There is one exception: when the prompt asks for the pre-run
   checklist, show it and wait for the answer before `kit start`
   (section "Pre-run checklist"). When that answer is not clear, ask one
   more question about it.
2. Use the home mode that the prompt names: `real`, `throwaway`, or
   `fixture` (a test of this task, with a fake model). The prompt is the
   yes of rule 3. When the prompt names no home mode, use `throwaway`.
3. Start the run with `kit start --unattended`. The kit then skips each
   step that needs the operator or the screen of the operator, with the
   reason `unattended`. Run every step of the plan in the order of the
   plan, also the steps that skip. Do not select steps. On macOS, each
   step runs `caffeinate -i`. The manifest line `meta awake` tells if
   the kit can use it. It stops the idle sleep only. A closed lid, a
   forced sleep, or a Mac on battery can still sleep. The steps of the
   kinds permission (also the write steps), new-chat, resume and
   interrupt give `fail clock-gap` when one turn of the guided watch, its
   last snapshot, or the wait for its end takes more than 60 s of wall
   time. Windows has no resume step. A shorter sleep, or a sleep outside
   these checks, can stay unseen. A permission step whose agent still
   works at the end of the dialog wait gives `fail busy-at-end`. The
   agent works when a line matches the busy regex and the screen changes
   2 times. The check reads a base screen first. A window of 5 s starts
   when the base read ends. A change counts when its read ends in the
   window. The first 3 reads after the base read count also when they end
   later, because a read on Windows can take more than 2 s. The check
   stops when it sees the second change, and after 20 s at most. A busy line on a screen that does not
   change is a stale line: the step gives `ok no-dialog`. These two
   checks are on Linux, macOS and Windows.
4. Do not install a tool. Record the missing tool in your last message.
   When the answer to the pre-run checklist tells you to install a tool,
   that answer is the yes of rule 11.
5. When a step fails two times, go to the next step.
6. When a step prints `operator` (exit code 4), do not run it again. Go to
   the next step.
7. When the kit cannot download or cannot start a run, stop. Write the
   reason in your last message.
8. Do steps 6 and 7 of the task as for a run with a person. Your last
   message is the result: the archive path, the run path, and the summary.
   The operator reads it when the operator comes back.

All other rules stay. Rules 4 to 10 and 13 are as important in an
unattended run as in a run with a person.

The exit codes of each `kit` command:

| Code | Meaning |
|---|---|
| 0 | ok |
| 1 | The command failed. Read its output. |
| 2 | Bad use: a wrong command or a wrong argument. |
| 3 | A needed tool is missing. A step then prints `skip`. |
| 4 | The operator must act. The command prints `operator: <action>` lines. |

## Pre-run checklist

The checklist tells the operator what the run will do and what can stop
it. The operator reads it before the run starts. Then the operator can
skip an agent, give a missing tool, or fix a login before the run uses
hours on steps that fail.

Make the checklist in these runs:

- An unattended run whose prompt asks for the pre-run checklist. Make it
  after step 2 and before step 3.
- A run with a person. Ask the operator for the home mode of step 3
  first. Then make the checklist, before `kit start`. Show the list of
  steps of step 4 after the answer.

Do not make it in an unattended run whose prompt does not ask for it.

Before you make the checklist, run these commands. The example is for an
unattended run with the home mode `real`. Use the home mode of the
prompt, or of the answer in step 3. In a run with a person, do not add
`--unattended`. Always give `--home`: then the plan does not use the
skipped agents of an earlier run.

```sh
kit version
kit doctor
kit plan --home real --unattended
```

The checklist has these items, one line each, in this order:

1. Kit: the kit version and the OS.
2. Home mode: the home mode. For `real`, the facts of rule 3.
3. Missing tools: each tool that the doctor did not find, and the steps
   that skip because of it. Write "none" when no tool is missing.
4. Agents: one line for each agent of the plan, with its version from
   the doctor, its number of steps, and the sum of its model turns
   (`cost=turns:N`). Add this sentence to each line of an agent that has
   a step with `needs=login`: "The kit cannot test the login, the API key
   or the plan limit before a step runs. Confirm that this login works
   and has quota."
5. Skips: the number of steps that skip, for each reason, for example
   `unattended`, `no-login` or `needs-fixture`.
6. Sandbox and network: the `orchestrator_sandbox:` line of the doctor,
   and a line when your shell has no network. Write "none" when the
   doctor shows no sandbox.
7. Traces: the steps that the prompt asks you to trace. Write "none" when
   the prompt asks for no trace.

End the checklist with this question: "Answer go, or tell me what to
change." Then wait for the answer. The operator can answer with one or
more of these:

- Go: start the run.
- Skip an agent: add `--skip-agent AGENT` to `kit start` for each agent
  to skip, for example `--skip-agent gemini`. AGENT is the name of the
  agent in the plan. `kit step` then skips each step of that agent with
  the reason `by-operator`, and the archive records each skip.
- Install a tool: the answer is the yes of rule 11. Install the tool,
  then run the `kit doctor` and `kit plan` commands above again, and
  tell the operator the lines that changed.
- Trace a step: add the step to the traces (section "Traces").
- The operator fixed something, for example a login or an API key, and
  says go: start the run.

When the answer is not clear, ask one question about it. In an
unattended run, after the answer, obey the section "Unattended runs":
ask no more questions.

## Steps

Caution: a sandbox can stop the download in step 1. An example is Codex
CLI in the `workspace-write` mode with the network off. If the download
fails, tell the operator that your shell has no network. Do not try a
different source.

1. Get the kit. When the prompt of the operator gave you the download
   command and you ran it, the kit is ready: `DIR` is the folder that
   holds `agent-signals-kit`. Go to the command that shows the kit
   version, below.

   Else make a new, empty folder outside each project folder and
   outside each agent folder, for example with `mktemp -d`. In this file,
   that folder is `DIR`.
   - Linux or macOS:

     ```sh
     curl -fsSL https://xsavikx.github.io/agent-signals/kit.sh | sh -s -- --get DIR
     ```

   - Windows, in PowerShell:

     ```powershell
     $env:AGENT_SIGNALS_GET='DIR'; irm https://xsavikx.github.io/agent-signals/kit.ps1 | iex
     ```

   The command prints this line:

   ```text
   kit: ready DIR/agent-signals-kit
   ```

   From now on, `kit` means the command below, without the last word
   `version`, and `kit doctor` means that command with the word `doctor`.
   Run the command to see the kit version.
   - Linux or macOS:

     ```sh
     sh DIR/agent-signals-kit/probes/agent/kit.sh version
     ```

   - Windows, in PowerShell. Keep `-ExecutionPolicy Bypass`. Without it,
     PowerShell can refuse to run the script. Use `pwsh` (PowerShell 7)
     when the command `pwsh` exists. Else use `powershell` (Windows
     PowerShell 5.1). The steps run in the same PowerShell as the kit.

     ```powershell
     pwsh -NoProfile -ExecutionPolicy Bypass -File DIR\agent-signals-kit\probes\agent\kit.ps1 version
     ```

   In Git Bash on Windows, the `sh` command also works: `kit.sh` gives the
   command to PowerShell by itself.

   The file `DIR/agent-signals-kit/AGENTS.md` is this task, for the kit
   that you downloaded. If it differs from the text that you read, obey
   `AGENTS.md`.

2. Run the doctor. It only collects facts. It starts no agent.

   ```sh
   kit doctor
   ```

   Read each line. Tell the operator the OS, the tools and the agents that
   it found. If a tool is missing, ask the operator. Install it only after
   a yes. If an `orchestrator_sandbox:` line shows a sandbox, or if the
   output shows no network, tell the operator. A test session in a sandbox
   can fail or give wrong signals.

3. Start the run. Do not use the home mode `fixture`: it is for CI and
   for tests of this task. Use it only when the prompt names it. In an
   unattended run, use the home mode of the prompt and add `--unattended`:

   ```sh
   kit start --home real --unattended --out DIR
   ```

   Else first ask the operator for the home mode: `throwaway`
   (a new, empty home folder with no login) or `real`. Use `throwaway`
   when the operator gives no answer.

   Caution: `--home real` uses the real login and the real home folder of
   the operator. Tell the operator rule 3 before you ask for it.

   Caution: the `probe` step reads the machine in each home mode, also in
   `throwaway`. It lists the processes of the agents, and the names, sizes
   and times of the files in the real agent folders. It reads no login
   file and no transcript. Tell the operator this before you ask.

   ```sh
   kit start --home throwaway --out DIR
   ```

   In both cases, when the operator skipped an agent in the answer to
   the pre-run checklist, add `--skip-agent AGENT` for each skipped agent.

   The command prints `run: <path>`. Keep the path. A later `kit` command
   finds the run by itself.

4. Get the plan of the run, and ask the operator. With no argument, the
   plan uses the home mode and the skipped agents of the run of step 3.

   ```sh
   kit plan
   ```

   The plan prints one line for each step, for example:

   ```text
   step: probe@none needs=none cost=none measures=The full probe kit
   step: permission-claude@tmux needs=login cost=turns:1 measures=A test session skip=no-login
   ```

   The kinds of steps:
   - `probe`: the full probe kit, with no key press.
   - `terminals`: the terminal probe of macOS. It can open an Automation
     dialog on the screen of the operator.
   - `first-run`: a start of an agent with a throwaway home and no login.
   - `permission`: a test session that asks for a file write and waits
     for the permission dialog.
   - `new-chat`, `resume`, `interrupt`: a test session that starts a new
     chat, starts again with its resume command, or stops a long reply.
   - `real-session`: a session that the operator starts in a real
     terminal. The kit only watches it.

   The plan has steps only for the agents of `steps.tsv`. The `probe` step
   also reads the other agents that the doctor found.

   In an unattended run, do not show the list, and run every step of
   the plan (section "Unattended runs"). A step of an agent that the
   operator skipped prints `skip by-operator`. That is a result.

   You showed the pre-run checklist before step 3. Now show the list.
   The list can have more than 40 lines.
   Group the lines by kind, and name the agents and the backends of each
   kind. Mark each step that needs the operator, a login or the screen,
   and each step that costs model turns (`cost=turns:N`) on the plan of
   the login. A step with `skip=no-login` does not run in a throwaway
   home. A `real-session` step needs the operator at a terminal, and it
   runs only after a yes for that step. Ask the operator which steps to
   run. Run only the steps that the operator accepts.

5. Run each accepted step, one at a time, in the order of the plan.

   Caution: a step can run for more than 2 minutes. Give your shell tool a
   time limit of 10 minutes for each step. If your tool cannot do that,
   run the step in the background and read its output every 30 seconds.
   Do not stop a step that runs. Do not start a step while another step
   runs, also when your shell tool stops waiting for the first step. The
   kit refuses the second step with exit code 2 and the line `another kit
   step runs in this run`. Wait until the first step prints its `step:`
   line, then go on. When your shell tool ended the `kit step` command with
   SIGINT, SIGTERM or SIGHUP, the step stops its session, adds its line to
   `summary.txt` in the run folder and ends. Read its result there. When
   the tool ended the command with SIGKILL, the step adds no line. Then
   wait until `kit step` no longer refuses with exit code 2, and run the
   step again.

   ```sh
   kit step NAME@BACKEND
   ```

   The step can print `kit:` lines. They tell the progress and the count
   of the scrub changes, and a time in them is an estimate. The last line
   gives the result: `step: <name>@<backend> ok`, `skip`, `fail` or
   `operator`, then the reason.
   - `ok` or `skip`: go to the next step. A skip is a result, not an
     error.
   - `operator` (exit code 4): the step prints `operator: <action>` lines.
     Tell the operator each action. Wait until the operator says that the
     action is done. Then run the same step again with `--ready`:

     ```sh
     kit step NAME@BACKEND --ready
     ```

   - `fail`: run the step one more time. If it fails again, stop that
     step, tell the operator, and go to the next step.

   To see the screen of a test session, use `kit session screen NAME`.
   Do not use another command to read it.

6. Check the run, and read each file.
   1. Stop each test session that the kit started. This command stops
      only the sessions of the kit.

      ```sh
      kit session stop --all
      ```

   2. Run the check:

      ```sh
      kit check
      ```

      `check: <reason>` lines and exit code 1 tell what is wrong. Fix
      only what the check names.
   3. Read every file in the run folder, from the first line to the last
      line. Find each name of a project, a person, a company or a host
      that the scrub did not change. Replace each one with `example`.
      A file list of a first-run step can have thousands of lines. For
      such a list, search for names and read each distinct folder.
      The scrub writes `~`, `/work/example`, `-work-example` and
      `<sandbox>` in paths. These words are not a fault.
   4. Record each changed file. REASON is one of `project`, `person`,
      `company`, `host`, `path` or `other`.

      ```sh
      kit edit FILE REASON
      ```

   5. Run `kit check` again. Do this until it prints `check: ok`.

7. Hand over the run. `kit check` prints these lines:

   ```text
   check: ok
   run: <path>
   archive: <path>
   ```

   Give the operator the archive path, the run path, and a summary of
   five lines or fewer: the steps that ran, their results, and the steps
   that failed or need the operator. Do not post the archive. Do not
   delete the run folder. Tell the operator that `DIR` holds the kit, and
   that the operator can delete it.

## Traces

Make a trace only when the prompt of the operator asks for a trace. A
trace records one step of the plan: the network hosts and, on Linux, the
files that the agent writes. Do not trace a `real-session` step. The
operator starts the agent of that step, so its trace has no network hosts
and can miss its files. When the prompt names a `real-session` step, run
it with `kit step`, and tell the operator that it has no trace. Only the home mode `fixture` keeps a
terminal record, so a run with the home mode `real` or `throwaway` has
none. The section "Traces" of `probes/README.md` in the kit folder tells
what a trace holds. Traces run on Linux and macOS, not on Windows.

CAUTION: With `--home real`, the trace records the writes of each process
of the account in the hidden folders of the home. Before you ask the
question of rule 3, also tell the operator this fact. Ask the operator to
stop the other agent sessions, editors and tools for the time of the
trace. In an unattended run, the prompt must name the home mode and ask
for traces. Then the prompt is the yes of the operator.

Do the task as written, with these changes in step 5:

1. For each step that the prompt names, run `kit trace` in place of
   `kit step`. Run the other steps with `kit step`, as step 5 tells: the
   accepted steps in a run with a person, and all the steps of the plan
   in an unattended run. Keep the order of the plan.

   ```sh
   kit trace NAME@BACKEND
   ```

   Add `--checks terminal,network,files,ebpf` only when the prompt asks
   for the ebpf check. That check runs bpftrace as root with `sudo -n`,
   and works only on Linux. Do not run `sudo -v` yourself. When the trace
   skips the check, `meta.skipped` of `trace.json` gives the reason. Tell
   the operator that reason.

   Before each trace, read the `step` lines of `manifest.tsv` in the run
   folder. Give your shell tool a time limit of 10 minutes, as for
   `kit step`. Only one trace can run in a run at a time. The command prints the line
   of the step, then `trace: RUN/traces/NN-NAME@BACKEND`. It exits with
   the code of the step.
2. When the trace prints `operator` (exit code 4), do as for `kit step`.
   Tell the operator each action, and wait until the operator says that
   the action is done. Then run the same trace again with `--ready`. When
   the first trace had a `--checks` argument, give the same argument
   again:

   ```sh
   kit trace NAME@BACKEND --ready
   ```

3. When a trace stops before its end, run `kit session stop --all`.
   Then compare the `step` lines of `manifest.tsv` with the lines that
   you read before the trace. When the trace added a line for the step,
   use the result of that line as in step 5. When the trace added no
   line for the step, the step has no result. Then run the same command with `kit step` in
   place of `kit trace`, with the same arguments, and use its result as
   in step 5. Tell the operator the reason of the trace failure.
4. Read `trace.json` in each trace folder. When it holds a name, a path or
   a host of the operator, tell the operator.
5. In step 7, also give the operator the path of each trace folder. The
   archive does not hold the `traces` folder. Do not post a trace.

## Done when

`kit check` prints `check: ok`. You read every file in the run folder. The
operator has the archive path and the summary.
