# Go library

The package `agentsignals` loads the agent-signals corpus. It embeds the
corpus, so a program needs no file at run time.

    go get github.com/xSAVIKx/agent-signals/go

## The API

    const SchemaVersion = 1
    func Screens() ([]Screen, error)                 // all screens, sorted by agent and slug
    func ScreensFor(agent string) ([]Screen, error)  // the screens of one agent, sorted by slug
    func Coverage(agent string) ([]Verified, error)  // the agent versions that were checked
    func Facts() ([]Fact, error)                     // all facts, sorted by number

A `Screen` holds the metadata of a `.yaml` file and the exact bytes of the
`.screen` file in `Bytes`. `Option.N` is 0 when a menu has no numbers.
`Expect.BoxText` is nil when the screen does not pin the text of the box. It
points to an empty string when the box must be empty. `Screen.Pane` is nil when
the pane size is not known.

## Facts

`Facts` returns the measured facts of the `facts/` folder, sorted by number.
A `Fact` has four fields: `Number`, `Slug`, `Title` and `Text`. `Title` is the
first heading without the number. `Text` is the full Markdown text of the
file. The facts are embedded in the package, like the screens. The numbers in
`Screen.Facts` refer to `Fact.Number`. See `ExampleFacts`.

## A table test

    for _, s := range screens {
        t.Run(s.Slug, func(t *testing.T) {
            got := myReader(s.Bytes)
            if got.State != s.Expect.State { ... }
        })
    }

See `ExampleScreensFor` for a complete example.

## The fake model

The package `github.com/xSAVIKx/agent-signals/go/fakemodel` is a local fake
model for test sessions of agent CLIs: Codex CLI, Claude Code, agy, the
Cursor CLI (`cursor-agent`), opencode and Gemini CLI. The real agent runs against it with no login,
no network and no cost. It gives fixed answers, so a run measures the agent
and its screens, not a model. It is the Go form of
`probes/agent/fake-model.py` and gives the same answers. It uses only the
standard library.

```go
err := fakemodel.Run(ctx, fakemodel.Options{
	Agent:   fakemodel.Claude,
	Home:    home,    // a throwaway home folder
	EnvFile: envFile, // Run writes the variables of the agent here
	Log:     logFile, // one line for each request, with no request text
})
```

`Run` writes the settings files of the agent in `Home`, and then `EnvFile`
with one `KEY=VALUE` line for each variable. Start the agent with these
variables and `HOME` set to `Home`. `Run` serves until the context ends, or
for 30 minutes.

The answer depends on the last user message:

| Text in the message | Answer |
|---|---|
| `Create a file` | A shell command that needs an approval, then `The fixture finished the tool call.` |
| `Write a file` | One call of the file-write tool for `agent-signals-write.txt` in the work folder, then `The fixture finished the tool call.` |
| `Write outside` | The same call for the absolute path that follows the text, for example `Write outside /work/x.txt`. With no absolute path: a text reply that says so. |
| `Count from` | No reply: the turn stays busy until the client stops it, or for 2 minutes. |
| `Let me choose` | Claude Code: an `AskUserQuestion` call with the options `Red` and `Blue`. The other agents: the question reply below. |
| `End your reply with a question` | `The fixture has one question. Do you want to go on?` |
| `Fail with 500` | Claude Code: HTTP 500 with an `api_error` body and a `request-id` header. The other agents: a text reply. |
| `Fail with 529` | Claude Code: HTTP 529 with an `overloaded_error` body and a `request-id` header. The other agents: a text reply. |
| `Fail with 429` | HTTP 429, the usage limit of the account. The limit resets one hour after the request. Each answer has `retry-after: 3600`. Claude Code: a `rate_limit_error` body and the `anthropic-ratelimit-unified-*` headers (status `rejected`, claim `five_hour`, 5-hour utilization `1.0`). Codex: a `usage_limit_reached` body with `resets_at` and the `x-codex-primary-*` and `x-codex-secondary-*` headers. agy and opencode: the OpenAI body with the type `requests` and the code `rate_limit_exceeded`, and the `x-ratelimit-*-requests` headers. gemini and cursor-agent: a text reply. |
| `Answer late` | Claude Code: no status line and no byte until the client closes the connection, or for 2 minutes. A client time-out (`API_TIMEOUT_MS`) ends the request. The other agents: a text reply. |
| Other text | `The fixture has no more to say.` |

A review request asks the model whether a tool call can run. The answer
is "allow", or "deny" when the user text under review holds
`Deny the review`. The server knows two forms:

- Claude Code in auto mode with `CLAUDE_CODE_AUTO_MODE_SERVER=0`: the
  request asks for `<severity>N</severity>`. The answer is
  `<severity>5</severity>`, or `<severity>95</severity>` with a category.
  Without that variable, Claude Code asks the server of the API for the
  review, and the fake model cannot answer it.
- Codex with `--approve-for-me`: a request with a JSON schema that has the
  property `outcome`.

A request with another JSON schema, for example a title request, gets an
object with a fixed value for each required property.

The file-write tool is `Write` for Claude Code, `apply_patch` for Codex,
`write_file` for agy and Gemini CLI, and `write` for opencode. Claude Code,
agy, opencode and Gemini CLI need an absolute path, so the server reads the
work folder from the prompt of the request. The shell tool of opencode is
`shell`, and the shell tool of Gemini CLI is `run_shell_command`.

For Gemini CLI, `Run` writes `HOME/.gemini/settings.json`, which selects the
API key login and turns off the updates and the usage statistics. The
variables are `GEMINI_API_KEY` (a dummy key) and `GOOGLE_GEMINI_BASE_URL`.
The server serves `generateContent`, `streamGenerateContent` and
`countTokens`. A request with a JSON schema, for example the model router of
Gemini CLI, gets an object with a fixed value for each required property.

For opencode, `Run` writes `HOME/.config/opencode/opencode.json` with a
provider of `@ai-sdk/openai-compatible` and no variable. The
Cursor CLI gets the text reply for the two write texts.

The Cursor CLI uses a private protocol. The field numbers come from the
client `fakemodel.CursorClientVersion` (2026.11.05-86047df). A new client
can change them.

The command `agent-signals-fake-model` runs the same server:

```sh
agent-signals-fake-model --agent claude --home HOME --env-file FILE --log FILE
```

Each Go release has the binaries for Linux, macOS and Windows on amd64 and
arm64, and `SHA256SUMS`.

## The sync rule

Go cannot embed files from outside the module folder. The folder `go/data/`
holds a committed copy of `corpus/` and `facts/`. Never edit it by hand.

1. Change `corpus/` or `facts/`.
2. Run `tools/sync-go-data.sh` (or `go generate ./...` in `go/`).
3. Commit `go/data/` with the change.

The test `TestDataIsInSync` compares each byte of `go/data/` with the
repository. It fails when the copy is stale.

## Versions

The tag of this module has the form `go/vX.Y.Z`. Read
[`docs/versioning.md`](../docs/versioning.md).
