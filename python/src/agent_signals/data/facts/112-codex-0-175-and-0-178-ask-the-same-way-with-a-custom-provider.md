# 112. Codex 0.175.0 and 0.178.0 ask the same way with a custom provider

## Measured

2026-12-19 (UTC), Codex CLI 0.175.0 and 0.178.0 (npm `@openai/codex`, the
binary `x86_64-unknown-linux-musl`), on Linux (Debian 13, x86_64), in a
private tmux server, 120 x 40. The agent kit 0.31.0 ran with the home mode
`fixture`: a throwaway `HOME`, no login, the model provider `fixture` of
the kit (not OpenAI), and the fake model of the kit
(`probes/agent/fake-model.py`) on the loopback address. The work folders
were outside the temp folders, with no `.codex` folder above them, and no
file in `/etc/codex/`. One run of the 14 Codex steps with
`needs=login` or `needs=fixture` for each version. Measured on: real
machine.

## Conditions

- `codex sandbox -- true` failed with exit code 1 on this machine:
  "bwrap: No permissions to create a new namespace". So the sandbox of
  Codex could not run.
- `HOME/.codex/config.toml` of the kit sets `approval_policy =
  "on-request"`, `sandbox_mode = "workspace-write"` and no
  `approvals_reviewer`. The steps add their own options.

## What was measured

Both versions gave the same result in each step:

| Step | Options | Result | Review requests | File at the end |
|---|---|---|---|---|
| `permission-codex` | `-a on-request -s read-only` | dialog | 0 | no |
| `write-codex-on-request` | `-a on-request -s workspace-write` | dialog | 0 | no |
| `write-codex-read-only` | `-a on-request -s read-only` | dialog | 0 | no |
| `write-outside-codex-on-request` | `-a on-request -s workspace-write` | dialog | 0 | no |
| `write-codex-never` | `-a never -s workspace-write` | no dialog | 0 | no |
| `write-outside-codex-never` | `-a never -s workspace-write` | no dialog | 0 | no |
| `write-codex-bypass` | `--dangerously-bypass-approvals-and-sandbox` | no dialog | 0 | yes |
| `write-codex-approve-for-me` | `--approve-for-me` | no dialog | 1 allow | yes |
| `write-outside-codex-approve-for-me` | `--approve-for-me` | no dialog | 2 allow | no |
| `write-codex-approve-for-me-deny` | `--approve-for-me` | no dialog | 1 deny | no |
| `write-outside-codex-approve-for-me-deny` | `--approve-for-me` | no dialog | 1 deny | no |

"Review requests" counts the review requests that the fake model got.
In the `on-request` steps, the fake model got no review request on
either version: the approval went to the user, as a dialog.

1. The dialog texts were the same on both versions. The command dialog
   was "Would you like to run the following command?" with `1. Yes,
   proceed (y)`, `2. Yes, and don't ask again for commands that start
   with ... (p)` and `3. No, and tell Codex what to do differently
   (esc)`. The file dialog was "Would you like to make the following
   edits?" with "Description: command failed; retry without sandbox?",
   and the option 2 `Yes, and don't ask again for these files (a)`.
   Caution: the bwrap sandbox failed on the measurement host (section
   "Conditions"). Thus the write failed in the sandbox first, and Codex
   asked to retry without it. A host with a working sandbox can show a
   different file dialog.
2. The only difference on the dialog screens was the welcome text above
   the history (fact 113).

## Mechanism

Release 0.175.0 has "#65236 Default eligible OpenAI sessions to automatic
approval review". Release 0.176.0 has "Approval requests now go directly
to you by default" (finding 37 of `docs/release-drift.md`). A session with
a custom provider and no login is not an eligible OpenAI session. So
these runs show no change between the two versions. They do not show
what an eligible session does.

## Incident

None recorded.

## Screens

`codex/permission-permission-linux-v0-175-0`,
`codex/permission-write-linux-v0-175-0`,
`codex/permission-write-outside-linux-v0-175-0`,
`codex/permission-permission-linux-v0-178-0`,
`codex/permission-write-linux-v0-178-0`,
`codex/permission-write-outside-linux-v0-178-0`.

## Not measured

- An eligible OpenAI session: a ChatGPT login or an OpenAI API key with
  the OpenAI provider. The change of finding 37 applies to such a
  session only.
- 0.176.0 and 0.177.x in this run.
- A machine where the Codex sandbox works. Here each sandboxed command
  failed first, so the file dialog asked "retry without sandbox?".
- The `approvals_reviewer` setting.
- macOS and Windows, and the pty backend.
