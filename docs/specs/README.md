# Shared specs

This folder holds specs that more than one tool uses. agent-signals keeps
the text. The tools that use a spec own its content.

Rules:

- One file holds one version of a spec. The file name ends with the
  version, for example `-v1.md`.
- Do not change the meaning of a published version. A change goes into a
  new file with the next version.
- A fix of a typing error that does not change the meaning can go into
  the same file.

| File | Versions | Users |
|---|---|---|
| [handoff-and-operator-tools-v1.md](handoff-and-operator-tools-v1.md) | `handoff-note/1`, `operator-tools/1` | Agents World (aw), tg-bridge |
