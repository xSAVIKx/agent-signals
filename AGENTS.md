# Instructions for agents

This repository holds measured signals of AI coding agents: terminal
screens, hook payloads, session files and open files. Tools such as aw and
tg-bridge test their readers against it.

Read `CLAUDE.md` first. Its rules apply to every agent, not only to Claude:
no secrets, no host details, no session details, Conventional Commits, and
prose in ASD-STE100 Simplified Technical English.

## Read the data from outside the repository

An agent that only reads the data does not need a clone. Start with
<https://xsavikx.github.io/agent-signals/llms.txt>. It links `corpus.json`,
`facts.json`, and a Markdown copy of each page.

## Jobs

Each job has a task file. Follow the task file step by step.

| Job | Task file |
|---|---|
| Run the probe kit on a real machine and send the file | `tasks/run-the-kit.md` |
| Run the agent kit as the orchestrator: steps, test sessions and checks | `tasks/run-the-kit-as-an-agent.md` |
| Write a fact from probe or scenario output | `tasks/write-a-fact.md` |
| Add a probe for a new agent or a new OS | `tasks/add-a-probe.md` |
| Add an agent to the roadmap, the probes and CI | `tasks/add-an-agent.md` |

## Where things are

| Path | Content |
|---|---|
| `docs/roadmap.md` | The agents to cover, in order, and the state of each cell of the matrix. |
| `docs/detection.md` | How a tool finds an agent process, links it to its session and reads its state. |
| `docs/os-checks.md` | For each OS: how to see a process, its terminal, its open files and its folder. |
| `docs/ci-secrets.md` | The repository secrets that the model scenarios need. |
| `probes/README.md` | The rules for a probe, and the kit. |
| `scenarios/README.md` | The rules for a scenario. |
| `facts/README.md` | The parts of a fact. |
| `docs/format.md` | The format of a screen. |
| `docs/release-drift.md` | The changelog lines that can make a fact or a screen stale. `python3 -I tools/version-drift.py` prints how far the corpus is behind each agent. |
| `docs/versioning.md` | The versions of the corpus and of the libraries, and the tags. |
| `docs/design/` | The design of the probes, of the agent kit and of the traces. |
| `docs/specs/` | Specs that more than one tool uses, one file for each version. |
| `fixtures/` | Test files for the specs in `docs/specs/`, and the usage-limit records of the agents (`fixtures/usage-limit/1/`, made by `tools/make-limit-fixtures.py`). One folder for each format version. |

## Checks before a commit

1. `sh tools/check.sh`. It makes the data copies for the Go and the Python
   library, runs the checks of the CI workflow, and prints one line for
   each check. Give one or more names to run only these checks, for
   example `sh tools/check.sh go-tools validate`. A line with `skip` names
   a tool that this machine does not have. CI runs that check.
2. `sh tools/test-agent-kit.sh FILE ...` for a change in `probes/agent/`,
   with the files of `tools/agent-kit-tests/` for that part. With no FILE,
   it runs all of them. `KIT_TEST_JOBS=6 sh tools/test-agent-kit.sh` runs
   six files at the same time and took 8 min on a machine with 12 CPUs.
3. `sh tools/kit-repeat.sh -n 3` when a change can make a kit step flaky.
   It runs the fixture steps 3 times and names each step whose result
   changes.
