package fakemodel

import (
	"bytes"
	"compress/gzip"
	"encoding/json"
	"io"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"time"
)

// The kinds of answer.
const (
	kindText     = "text"
	kindTool     = "tool"
	kindHold     = "hold"
	kindChoice   = "choice"
	kindQuestion = "question"
	kindWrite    = "write"
	// A review answer. The log names the verdict: "review allow" or
	// "review deny".
	kindReview = "review"
	// The answer to a request with a JSON schema that is not a review.
	kindStructured = "structured"
	// The usage limit: HTTP 429 (TriggerFail429).
	kindLimit = "error 429"
)

// claudeFault is an error answer of the Messages API. A zero status sends
// nothing: the server waits until the client closes the connection.
type claudeFault struct {
	trigger, kind string
	status        int
	errType, text string
}

// claudeFaults are the error answers for Claude Code, in the order of the
// check.
var claudeFaults = []claudeFault{
	{TriggerFail500, "error 500", 500, "api_error", "Internal server error"},
	{TriggerFail529, "error 529", 529, "overloaded_error", "Overloaded"},
	{TriggerLate, "late", 0, "", ""},
}

// severityForm is the text of the Claude Code review prompt that asks for
// the verdict.
const severityForm = "<severity>N</severity>"

// verdict returns "deny" when TEXT holds TriggerDeny, else "allow".
func verdict(text string) string {
	if strings.Contains(text, TriggerDeny) {
		return "deny"
	}
	return "allow"
}

// fill returns a value for the JSON SCHEMA: the first enum value, "Fixture"
// for a string, 0 for a number, false for a boolean, and an object with each
// required property. For the property "outcome" the value is VERDICT.
func fill(schema map[string]any, verdictValue string) any {
	if e := list(schema["enum"]); len(e) > 0 {
		return e[0]
	}
	switch schema["type"] {
	case "object":
		out := map[string]any{}
		props := obj(schema["properties"])
		for _, r := range list(schema["required"]) {
			name, _ := r.(string)
			if name == "outcome" {
				out[name] = verdictValue
				continue
			}
			out[name] = fill(obj(props[name]), verdictValue)
		}
		return out
	case "array":
		return []any{}
	case "number", "integer":
		return 0
	case "boolean":
		return false
	}
	return "Fixture"
}

// classify returns the kind of answer for the last user text.
func classify(text string, hasTools bool) string {
	switch {
	case !hasTools:
		return kindText
	case strings.Contains(text, TriggerHold):
		return kindHold
	case strings.Contains(text, TriggerTool):
		return kindTool
	case strings.Contains(text, TriggerWrite), strings.Contains(text, TriggerWriteOutside):
		return kindWrite
	case strings.Contains(text, TriggerChoice):
		return kindChoice
	case strings.Contains(text, TriggerQuestion):
		return kindQuestion
	}
	return kindText
}

// absPath matches an absolute path: /x on Unix, or C:\x on Windows.
var absPath = regexp.MustCompile(`(?:[A-Za-z]:\\|/)[^\s"'<>]+`)

// writePath returns the path of a write call for the user TEXT, or "" when
// TriggerWriteOutside has no absolute path after it. CWD is the work folder,
// or "" for a relative path.
func writePath(text, cwd string) string {
	if i := strings.Index(text, TriggerWriteOutside); i >= 0 {
		return strings.TrimRight(absPath.FindString(text[i+len(TriggerWriteOutside):]), ".,;:)")
	}
	switch {
	case cwd == "":
		return WriteFile
	case strings.Contains(cwd, `\`) && !strings.Contains(cwd, "/"):
		return strings.TrimRight(cwd, `\`) + `\` + WriteFile
	}
	return strings.TrimRight(cwd, "/") + "/" + WriteFile
}

// labelValue returns the rest of the line after LABEL in TEXT, or "".
func labelValue(text, label string) string {
	i := strings.Index(text, label)
	if i < 0 {
		return ""
	}
	v, _, _ := strings.Cut(text[i+len(label):], "\n")
	return strings.TrimSpace(v)
}

// textOf returns the text of a message content: a string, or a list of parts
// with "text".
func textOf(content any) string {
	if s, ok := content.(string); ok {
		return s
	}
	var out []string
	for _, c := range list(content) {
		if t, ok := obj(c)["text"].(string); ok {
			out = append(out, t)
		}
	}
	return strings.Join(out, " ")
}

func obj(v any) map[string]any {
	m, _ := v.(map[string]any)
	return m
}

func list(v any) []any {
	l, _ := v.([]any)
	return l
}

func hasTools(body map[string]any) bool { return len(list(body["tools"])) > 0 }

// hasTool reports whether the request offers the tool NAME.
func hasTool(body map[string]any, name string) bool {
	for _, t := range list(body["tools"]) {
		if obj(t)["name"] == name {
			return true
		}
	}
	return false
}

// marshal returns the JSON of V with no HTML escapes, as the real APIs
// write it: "<" stays "<", not "\u003c".
func marshal(v any) []byte {
	var buf bytes.Buffer
	e := json.NewEncoder(&buf)
	e.SetEscapeHTML(false)
	e.Encode(v)
	return bytes.TrimSuffix(buf.Bytes(), []byte("\n"))
}

func sse(event string, data any) []byte {
	b := marshal(data)
	head := ""
	if event != "" {
		head = "event: " + event + "\n"
	}
	return []byte(head + "data: " + string(b) + "\n\n")
}

// readBody returns the request body. Go removes the chunked encoding; this
// removes gzip.
func readBody(r *http.Request) ([]byte, error) {
	b, err := io.ReadAll(r.Body)
	if err != nil {
		return nil, err
	}
	if r.Header.Get("Content-Encoding") == "gzip" {
		z, err := gzip.NewReader(bytes.NewReader(b))
		if err != nil {
			return nil, err
		}
		return io.ReadAll(z)
	}
	return b, nil
}

// post answers the JSON APIs of Codex, Claude Code and agy.
func (s *server) post(w http.ResponseWriter, r *http.Request) {
	var body map[string]any
	if raw, err := readBody(r); err == nil {
		json.Unmarshal(raw, &body)
	}
	if body == nil {
		body = map[string]any{}
	}
	rid := s.nextID()
	path := r.URL.Path
	if strings.HasSuffix(path, ":countTokens") {
		s.note("POST %s %s reply", path, rid)
		sendJSON(w, http.StatusOK, map[string]any{"totalTokens": 1})
		return
	}
	if strings.HasSuffix(path, "/count_tokens") {
		s.note("POST %s %s reply", path, rid)
		sendJSON(w, http.StatusOK, map[string]any{"input_tokens": 1})
		return
	}
	model, _ := body["model"].(string)
	if model == "" {
		model = agyModel
	}
	stream := true
	var kind string
	var chunks [][]byte
	var whole func() any
	switch {
	case strings.HasSuffix(path, "/responses"):
		var items []any
		kind, items = codexAnswer(body)
		chunks = codexStream(rid, kind, items)
		if kind != kindHold && kind != kindLimit && !strings.HasPrefix(kind, kindReview) && kind != kindStructured {
			kind = "reply"
		}
	case strings.HasSuffix(path, "/messages"):
		var text string
		kind, text = claudeAnswer(body)
		stream, _ = body["stream"].(bool)
		chunks = claudeStream(rid, model, kind, text)
		k, t := kind, text
		whole = func() any { blocks, stop := claudeBlocks(k, t); return claudeMessage(rid, model, blocks, stop) }
	case strings.HasSuffix(path, ":generateContent") || strings.HasSuffix(path, ":streamGenerateContent"):
		var text string
		model, _, _ = strings.Cut(path[strings.LastIndex(path, "/")+1:], ":")
		kind, text = geminiAnswer(body)
		stream = strings.HasSuffix(path, ":streamGenerateContent")
		chunks = geminiStream(rid, model, kind, text)
		k, t, m := kind, text, model
		whole = func() any { return geminiMessage(rid, m, k, t) }
	case strings.HasSuffix(path, "/chat/completions"):
		var text string
		chat := Agy
		if s.agent == OpenCode {
			chat = OpenCode
		}
		kind, text = agyAnswer(body, chat)
		stream, _ = body["stream"].(bool)
		chunks = agyStream(rid, model, kind, text, chat)
		k, t := kind, text
		whole = func() any { return agyMessage(rid, model, k, t, chat) }
	default:
		s.note("POST %s %s unknown", path, rid)
		sendJSON(w, http.StatusNotFound, map[string]any{})
		return
	}
	s.note("POST %s %s %s", path, rid, kind)
	if kind == kindLimit {
		headers, data := limitAnswer(path, rid, time.Now())
		for _, h := range headers {
			w.Header().Set(h[0], h[1])
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Content-Length", strconv.Itoa(len(data)))
		w.WriteHeader(http.StatusTooManyRequests)
		w.Write(data)
		return
	}
	for _, f := range claudeFaults {
		if kind != f.kind {
			continue
		}
		if f.status == 0 {
			hold(r)
			s.note("hold ended")
			return
		}
		// The real API names the request in the header request-id.
		w.Header().Set("request-id", rid)
		sendJSON(w, f.status, map[string]any{
			"type":       "error",
			"error":      map[string]any{"type": f.errType, "message": f.text},
			"request_id": rid,
		})
		return
	}
	if !stream && kind != kindHold {
		sendJSON(w, http.StatusOK, whole())
		return
	}
	w.Header().Set("Content-Type", "text/event-stream")
	w.Header().Set("Cache-Control", "no-cache")
	w.Header().Set("Connection", "close")
	w.WriteHeader(http.StatusOK)
	f, _ := w.(http.Flusher)
	if f != nil {
		f.Flush()
	}
	for _, c := range chunks {
		if _, err := w.Write(c); err != nil {
			return
		}
		if f != nil {
			f.Flush()
		}
	}
	if kind == kindHold {
		hold(r)
		s.note("hold ended")
	}
}

// ---------------------------------------------------------------- limit

// pyPair is one key and value of a pyObject.
type pyPair struct {
	k string
	v any
}

// pyObject writes a JSON object in the form of json.dumps of Python: the
// keys in the given order, with ", " and ": " as separators. agy shows the
// raw body of a 429, so the Go and the Python answers must give the same
// bytes. A value is a []pyPair (an object) or a value for marshal.
func pyObject(pairs []pyPair) []byte {
	var b bytes.Buffer
	b.WriteByte('{')
	for i, p := range pairs {
		if i > 0 {
			b.WriteString(", ")
		}
		b.Write(marshal(p.k))
		b.WriteString(": ")
		if inner, ok := p.v.([]pyPair); ok {
			b.Write(pyObject(inner))
		} else {
			b.Write(marshal(p.v))
		}
	}
	b.WriteByte('}')
	return b.Bytes()
}

// limitAnswer returns the headers and the body of the HTTP 429 answer for
// the API PATH. NOW is the time of the request.
func limitAnswer(path, rid string, now time.Time) ([][2]string, []byte) {
	secs := int64(LimitReset / time.Second)
	reset := now.Unix() + secs
	headers := [][2]string{{"retry-after", strconv.FormatInt(secs, 10)}}
	switch {
	case strings.HasSuffix(path, "/messages"):
		// The real API names the request in the header request-id.
		headers = append(headers,
			[2]string{"request-id", rid},
			[2]string{"anthropic-ratelimit-unified-status", "rejected"},
			[2]string{"anthropic-ratelimit-unified-reset", strconv.FormatInt(reset, 10)},
			[2]string{"anthropic-ratelimit-unified-representative-claim", "five_hour"},
			[2]string{"anthropic-ratelimit-unified-5h-status", "rejected"},
			[2]string{"anthropic-ratelimit-unified-5h-reset", strconv.FormatInt(reset, 10)},
			[2]string{"anthropic-ratelimit-unified-5h-utilization", "1.0"},
		)
		return headers, pyObject([]pyPair{
			{"type", "error"},
			{"error", []pyPair{
				{"type", "rate_limit_error"},
				{"message", "This request would exceed your account's rate limit. Please try again later."},
			}},
			{"request_id", rid},
		})
	case strings.HasSuffix(path, "/responses"):
		week := int64(7 * 24 * time.Hour / time.Second)
		headers = append(headers,
			[2]string{"x-codex-primary-used-percent", "100"},
			[2]string{"x-codex-primary-window-minutes", "300"},
			[2]string{"x-codex-primary-reset-at", strconv.FormatInt(reset, 10)},
			[2]string{"x-codex-secondary-used-percent", "50"},
			[2]string{"x-codex-secondary-window-minutes", "10080"},
			[2]string{"x-codex-secondary-reset-at", strconv.FormatInt(now.Unix()+week, 10)},
		)
		return headers, pyObject([]pyPair{{"error", []pyPair{
			{"type", "usage_limit_reached"},
			{"message", "The usage limit has been reached"},
			{"plan_type", "plus"},
			{"resets_at", reset},
			{"resets_in_seconds", secs},
		}}})
	}
	headers = append(headers,
		[2]string{"x-ratelimit-limit-requests", "60"},
		[2]string{"x-ratelimit-remaining-requests", "0"},
		[2]string{"x-ratelimit-reset-requests", "1h0m0s"},
	)
	return headers, pyObject([]pyPair{{"error", []pyPair{
		{"message", "Rate limit reached for requests. Please try again in 1h0m0s."},
		{"type", "requests"},
		{"param", nil},
		{"code", "rate_limit_exceeded"},
	}}})
}

// ---------------------------------------------------------------- codex

// codexAnswer returns the kind and the output items. Only the items after the
// last user message count: a tool result of an earlier turn must not end a
// new turn.
func codexAnswer(body map[string]any) (string, []any) {
	if format := obj(obj(body["text"])["format"]); format["type"] == "json_schema" {
		schema := obj(format["schema"])
		if _, ok := obj(schema["properties"])["outcome"]; ok {
			v := verdict(inputText(body["input"]))
			out := marshal(fill(schema, v))
			return kindReview + " " + v, []any{codexText(string(out))}
		}
		out := marshal(fill(schema, ""))
		return kindStructured, []any{codexText(string(out))}
	}
	var items []map[string]any
	for _, i := range list(body["input"]) {
		if m := obj(i); m != nil {
			items = append(items, m)
		}
	}
	last := -1
	for n, i := range items {
		if i["role"] == "user" {
			last = n
		}
	}
	for _, i := range items[last+1:] {
		if i["type"] == "function_call_output" || i["type"] == "custom_tool_call_output" {
			return kindText, []any{codexText(ToolDone)}
		}
	}
	text := ""
	if last >= 0 {
		text = textOf(items[last]["content"])
	}
	if strings.Contains(text, TriggerFail429) {
		return kindLimit, nil
	}
	switch kind := classify(text, true); kind {
	case kindHold:
		return kind, nil
	case kindTool:
		args, _ := json.Marshal(map[string]any{
			"cmd":                 Command,
			"sandbox_permissions": "require_escalated",
			"justification":       "The kit fixture asks for this write.",
		})
		return kind, []any{map[string]any{
			"type":      "function_call",
			"call_id":   "fixture-call",
			"name":      "exec_command",
			"arguments": string(args),
		}}
	case kindWrite:
		path := writePath(text, "")
		if path == "" {
			return kindText, []any{codexText(NoPath)}
		}
		patch := "*** Begin Patch\n*** Add File: " + path + "\n+" + strings.TrimSuffix(WriteText, "\n") + "\n*** End Patch\n"
		return kind, []any{map[string]any{
			"type":    "custom_tool_call",
			"call_id": "fixture-write",
			"name":    "apply_patch",
			"input":   patch,
		}}
	case kindChoice, kindQuestion:
		return kind, []any{codexText(Question)}
	}
	return kindText, []any{codexText(Text)}
}

// inputText returns the text of all user messages of a Codex input list.
func inputText(input any) string {
	var out []string
	for _, i := range list(input) {
		if m := obj(i); m["role"] == "user" {
			out = append(out, textOf(m["content"]))
		}
	}
	return strings.Join(out, " ")
}

func codexText(text string) map[string]any {
	return map[string]any{
		"type":    "message",
		"role":    "assistant",
		"id":      "fixture-message",
		"content": []any{map[string]any{"type": "output_text", "text": text}},
	}
}

func codexStream(rid, kind string, items []any) [][]byte {
	out := [][]byte{sse("response.created", map[string]any{"type": "response.created", "response": map[string]any{"id": rid}})}
	if kind == kindHold {
		return out
	}
	for _, item := range items {
		out = append(out, sse("response.output_item.done", map[string]any{"type": "response.output_item.done", "item": item}))
	}
	usage := map[string]any{
		"input_tokens":          0,
		"output_tokens":         0,
		"total_tokens":          0,
		"input_tokens_details":  nil,
		"output_tokens_details": nil,
	}
	return append(out, sse("response.completed", map[string]any{"type": "response.completed", "response": map[string]any{"id": rid, "usage": usage}}))
}

// --------------------------------------------------------------- claude

// claudeAnswer returns the kind and the text. For kindWrite the text is the
// path. Claude Code 2.1.318 puts a "system" message after the user message,
// so the last user message counts.
func claudeAnswer(body map[string]any) (string, string) {
	if strings.Contains(textOf(body["system"]), severityForm) {
		var all []string
		for _, m := range list(body["messages"]) {
			all = append(all, textOf(obj(m)["content"]))
		}
		if verdict(strings.Join(all, " ")) == "deny" {
			return kindReview + " deny", ReviewDeny
		}
		return kindReview + " allow", ReviewAllow
	}
	var last map[string]any
	msgs := list(body["messages"])
	for i := len(msgs) - 1; i >= 0; i-- {
		if m := obj(msgs[i]); m != nil && m["role"] == "user" {
			last = m
			break
		}
	}
	content := last["content"]
	for _, c := range list(content) {
		if obj(c)["type"] == "tool_result" {
			return kindText, ToolDone
		}
	}
	text := textOf(content)
	if hasTools(body) {
		if strings.Contains(text, TriggerFail429) {
			return kindLimit, ""
		}
		for _, f := range claudeFaults {
			if strings.Contains(text, f.trigger) {
				return f.kind, ""
			}
		}
	}
	kind := classify(text, hasTools(body))
	switch {
	case kind == kindWrite:
		path := writePath(text, labelValue(textOf(body["system"]), "Primary working directory: "))
		if path == "" {
			return kindText, NoPath
		}
		return kind, path
	case kind == kindChoice && !hasTool(body, "AskUserQuestion"):
		return kindQuestion, Question
	case kind == kindQuestion:
		return kind, Question
	}
	return kind, Text
}

// claudeChoice is the input of the AskUserQuestion call.
var claudeChoice = map[string]any{
	"questions": []any{map[string]any{
		"question": "Which color do you like?",
		"header":   "Color",
		"options": []any{
			map[string]any{"label": "Red", "description": "The color red."},
			map[string]any{"label": "Blue", "description": "The color blue."},
		},
		"multiSelect": false,
	}},
}

func claudeBlocks(kind, text string) ([]any, string) {
	switch kind {
	case kindTool:
		return []any{map[string]any{
			"type":  "tool_use",
			"id":    "toolu_fixture",
			"name":  "Bash",
			"input": map[string]any{"command": Command, "description": "Create the test file"},
		}}, "tool_use"
	case kindWrite:
		return []any{map[string]any{
			"type":  "tool_use",
			"id":    "toolu_fixture_write",
			"name":  "Write",
			"input": map[string]any{"file_path": text, "content": WriteText},
		}}, "tool_use"
	case kindChoice:
		return []any{map[string]any{
			"type":  "tool_use",
			"id":    "toolu_fixture_choice",
			"name":  "AskUserQuestion",
			"input": claudeChoice,
		}}, "tool_use"
	}
	return []any{map[string]any{"type": "text", "text": text}}, "end_turn"
}

func claudeMessage(rid, model string, blocks []any, stop any) map[string]any {
	if blocks == nil {
		blocks = []any{}
	}
	return map[string]any{
		"id":            rid,
		"type":          "message",
		"role":          "assistant",
		"model":         model,
		"content":       blocks,
		"stop_reason":   stop,
		"stop_sequence": nil,
		"usage":         map[string]any{"input_tokens": 1, "output_tokens": 1},
	}
}

func claudeStream(rid, model, kind, text string) [][]byte {
	out := [][]byte{sse("message_start", map[string]any{"type": "message_start", "message": claudeMessage(rid, model, nil, nil)})}
	if kind == kindHold {
		return out
	}
	blocks, stop := claudeBlocks(kind, text)
	for i, b := range blocks {
		m := obj(b)
		var first, delta map[string]any
		if m["type"] == "text" {
			first = map[string]any{"type": "text", "text": ""}
			delta = map[string]any{"type": "text_delta", "text": m["text"]}
		} else {
			first = map[string]any{}
			for k, v := range m {
				first[k] = v
			}
			first["input"] = map[string]any{}
			in := marshal(m["input"])
			delta = map[string]any{"type": "input_json_delta", "partial_json": string(in)}
		}
		out = append(out,
			sse("content_block_start", map[string]any{"type": "content_block_start", "index": i, "content_block": first}),
			sse("content_block_delta", map[string]any{"type": "content_block_delta", "index": i, "delta": delta}),
			sse("content_block_stop", map[string]any{"type": "content_block_stop", "index": i}))
	}
	return append(out,
		sse("message_delta", map[string]any{
			"type":  "message_delta",
			"delta": map[string]any{"stop_reason": stop, "stop_sequence": nil},
			"usage": map[string]any{"output_tokens": 1},
		}),
		sse("message_stop", map[string]any{"type": "message_stop"}))
}

// ------------------------------------------------------------------ agy

// chatCwd is the label of the work folder in the system prompt of each
// Chat Completions agent.
var chatCwd = map[string]string{Agy: "Command Working Directory: ", OpenCode: "Working directory: "}

// agyAnswer returns the kind and the text for AGENT (agy or opencode). For
// kindWrite the text is the path.
func agyAnswer(body map[string]any, agent string) (string, string) {
	var last map[string]any
	msgs := list(body["messages"])
	for i := len(msgs) - 1; i >= 0; i-- {
		if m := obj(msgs[i]); m != nil && (m["role"] == "user" || m["role"] == "tool") {
			last = m
			break
		}
	}
	if last["role"] == "tool" {
		return kindText, ToolDone
	}
	text := textOf(last["content"])
	if hasTools(body) && strings.Contains(text, TriggerFail429) {
		return kindLimit, ""
	}
	kind := classify(text, hasTools(body))
	switch kind {
	case kindWrite:
		cwd := ""
		for _, m := range msgs {
			if v := labelValue(textOf(obj(m)["content"]), chatCwd[agent]); v != "" {
				cwd = v
				break
			}
		}
		if path := writePath(text, cwd); path != "" {
			return kind, path
		}
		return kindText, NoPath
	case kindChoice, kindQuestion:
		return kindQuestion, Question
	}
	return kind, Text
}

// chatCall is an assistant message with one call of the tool NAME.
func chatCall(id, name string, args map[string]any) (map[string]any, string) {
	b, _ := json.Marshal(args)
	call := map[string]any{
		"index":    0,
		"id":       id,
		"type":     "function",
		"function": map[string]any{"name": name, "arguments": string(b)},
	}
	return map[string]any{"role": "assistant", "tool_calls": []any{call}}, "tool_calls"
}

func agyDelta(kind, text, agent string) (map[string]any, string) {
	if agent == OpenCode && kind == kindWrite {
		return chatCall("call_fixture_write", "write", map[string]any{"path": text, "content": WriteText})
	}
	if agent == OpenCode && kind == kindTool {
		return chatCall("call_fixture", "shell", map[string]any{"command": Command})
	}
	if kind == kindWrite {
		args, _ := json.Marshal(map[string]any{"Path": text, "Content": WriteText})
		call := map[string]any{
			"index":    0,
			"id":       "call_fixture_write",
			"type":     "function",
			"function": map[string]any{"name": "write_file", "arguments": string(args)},
		}
		return map[string]any{"role": "assistant", "tool_calls": []any{call}}, "tool_calls"
	}
	if kind == kindTool {
		args, _ := json.Marshal(map[string]any{
			"CommandLine":       Command,
			"toolSummary":       "Test file creation",
			"WaitMsBeforeAsync": 5000,
		})
		call := map[string]any{
			"index":    0,
			"id":       "call_fixture",
			"type":     "function",
			"function": map[string]any{"name": "run_command", "arguments": string(args)},
		}
		return map[string]any{"role": "assistant", "tool_calls": []any{call}}, "tool_calls"
	}
	return map[string]any{"role": "assistant", "content": text}, "stop"
}

func agyChunk(rid, model string, delta map[string]any, finish any) map[string]any {
	return map[string]any{
		"id":      rid,
		"object":  "chat.completion.chunk",
		"created": time.Now().Unix(),
		"model":   model,
		"choices": []any{map[string]any{"index": 0, "delta": delta, "finish_reason": finish}},
	}
}

func agyStream(rid, model, kind, text, agent string) [][]byte {
	if kind == kindHold {
		return nil
	}
	delta, finish := agyDelta(kind, text, agent)
	end := agyChunk(rid, model, map[string]any{}, finish)
	end["usage"] = map[string]any{"prompt_tokens": 1, "completion_tokens": 1, "total_tokens": 2}
	return [][]byte{sse("", agyChunk(rid, model, delta, nil)), sse("", end), []byte("data: [DONE]\n\n")}
}

func agyMessage(rid, model, kind, text, agent string) map[string]any {
	delta, finish := agyDelta(kind, text, agent)
	return map[string]any{
		"id":      rid,
		"object":  "chat.completion",
		"created": time.Now().Unix(),
		"model":   model,
		"choices": []any{map[string]any{"index": 0, "message": delta, "finish_reason": finish}},
		"usage":   map[string]any{"prompt_tokens": 1, "completion_tokens": 1, "total_tokens": 2},
	}
}

// --------------------------------------------------------------- gemini

// geminiCwd is the label of the work folder in the first user message of
// Gemini CLI: the list of the workspace folders.
const geminiCwd = "**Workspace Directories:**\n  - "

// geminiText joins the text parts of PARTS that are not thoughts.
func geminiText(parts []any) string {
	var out []string
	for _, p := range parts {
		m := obj(p)
		if t, ok := m["text"].(string); ok && m["thought"] != true {
			out = append(out, t)
		}
	}
	return strings.Join(out, " ")
}

// lowerTypes returns V with each "type" of a schema in lower case. The older
// field responseSchema of the Gemini API uses OBJECT, STRING and INTEGER.
func lowerTypes(v any) any {
	switch x := v.(type) {
	case map[string]any:
		out := make(map[string]any, len(x))
		for k, e := range x {
			if s, ok := e.(string); ok && k == "type" {
				out[k] = strings.ToLower(s)
			} else {
				out[k] = lowerTypes(e)
			}
		}
		return out
	case []any:
		out := make([]any, len(x))
		for i, e := range x {
			out[i] = lowerTypes(e)
		}
		return out
	}
	return v
}

// geminiAnswer returns the kind and the text. For kindWrite the text is the
// path, for kindStructured it is the JSON text.
func geminiAnswer(body map[string]any) (string, string) {
	contents := list(body["contents"])
	var last map[string]any
	if len(contents) > 0 {
		last = obj(contents[len(contents)-1])
	}
	parts := list(last["parts"])
	// After a cancelled turn, the next user message holds the earlier
	// prompts too, as parts before the new one. The last text part is the
	// prompt.
	var texts []any
	for _, p := range parts {
		m := obj(p)
		if _, ok := m["text"].(string); ok && m["thought"] != true {
			texts = append(texts, p)
		}
	}
	if len(texts) > 1 {
		texts = texts[len(texts)-1:]
	}
	text := geminiText(texts)
	gen := obj(body["generationConfig"])
	schema := obj(gen["responseJsonSchema"])
	if schema == nil {
		schema = obj(gen["responseSchema"])
	}
	if schema != nil {
		// The model router and the other checks of Gemini CLI.
		return kindStructured, string(marshal(fill(obj(lowerTypes(schema)), verdict(text))))
	}
	for _, p := range parts {
		if _, ok := obj(p)["functionResponse"]; ok {
			return kindText, ToolDone
		}
	}
	kind := classify(text, hasTools(body))
	switch kind {
	case kindWrite:
		cwd := ""
		for _, c := range contents {
			if m := obj(c); m["role"] == "user" {
				if v := labelValue(geminiText(list(m["parts"])), geminiCwd); v != "" {
					cwd = v
					break
				}
			}
		}
		if path := writePath(text, cwd); path != "" {
			return kind, path
		}
		return kindText, NoPath
	case kindChoice, kindQuestion:
		return kindQuestion, Question
	}
	return kind, Text
}

func geminiParts(kind, text string) []any {
	switch kind {
	case kindTool:
		args := map[string]any{"command": Command, "description": "Create a test file"}
		return []any{map[string]any{"functionCall": map[string]any{"name": "run_shell_command", "args": args}}}
	case kindWrite:
		args := map[string]any{"file_path": text, "content": WriteText}
		return []any{map[string]any{"functionCall": map[string]any{"name": "write_file", "args": args}}}
	}
	return []any{map[string]any{"text": text}}
}

func geminiMessage(rid, model, kind, text string) map[string]any {
	return map[string]any{
		"candidates": []any{map[string]any{
			"content":      map[string]any{"role": "model", "parts": geminiParts(kind, text)},
			"finishReason": "STOP",
			"index":        0,
		}},
		"usageMetadata": map[string]any{"promptTokenCount": 1, "candidatesTokenCount": 1, "totalTokenCount": 2},
		"modelVersion":  model,
		"responseId":    rid,
	}
}

func geminiStream(rid, model, kind, text string) [][]byte {
	if kind == kindHold {
		return nil
	}
	return [][]byte{sse("", geminiMessage(rid, model, kind, text))}
}
