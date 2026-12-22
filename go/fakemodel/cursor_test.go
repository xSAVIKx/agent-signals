package fakemodel

import (
	"bytes"
	"compress/gzip"
	"encoding/hex"
	"io"
	"net/http"
	"os"
	"strings"
	"testing"
	"time"
)

func gz(t testing.TB, b []byte) []byte {
	t.Helper()
	var out bytes.Buffer
	z := gzip.NewWriter(&out)
	if _, err := z.Write(b); err != nil {
		t.Fatal(err)
	}
	if err := z.Close(); err != nil {
		t.Fatal(err)
	}
	return out.Bytes()
}

// cursorOpen starts a RunSSE stream of the run RID with the body BODY.
func cursorOpen(t *testing.T, base string, body []byte) *http.Response {
	t.Helper()
	resp, err := http.Post(base+"/agent.v1.AgentService/RunSSE", "application/connect+proto", bytes.NewReader(body))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { resp.Body.Close() })
	return resp
}

// cursorAppend sends the client message DATA to the run RID. With HEXA, the
// message is hex text in field 1, as in the older form of the client.
// Each body has gzip.
func cursorAppend(t *testing.T, base, rid string, data []byte, hexa bool) {
	t.Helper()
	msg := field{4, data}
	if hexa {
		msg = field{1, hex.EncodeToString(data)}
	}
	body := gz(t, pb(msg, field{2, pb(field{1, rid})}))
	req, err := http.NewRequest(http.MethodPost, base+"/aiserver.v1.BidiService/BidiAppend", bytes.NewReader(body))
	if err != nil {
		t.Fatal(err)
	}
	req.Header.Set("Content-Type", "application/proto")
	req.Header.Set("Content-Encoding", "gzip")
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	resp.Body.Close()
}

// A busy turn sends heartbeats, and a stop (field 4) ends it. The run
// message is a compressed envelope, and the two forms of BidiAppend work.
func TestCursorHoldEndsWithAStop(t *testing.T) {
	base, _, logPath, _ := start(t, "cursor")
	resp := cursorOpen(t, base, envelope(gz(t, pb(field{1, "run-h"})), 1))
	cursorAppend(t, base, "run-h", cursorMessage(TriggerHold, "/work/example"), true)
	beat := envelope(cursorHeartbeat, 0)
	got := make([]byte, len(beat))
	if _, err := io.ReadFull(resp.Body, got); err != nil || !bytes.Equal(got, beat) {
		t.Fatalf("the first message is not a heartbeat: %x %v", got, err)
	}
	// The hold also ends after holdTime, with the same bytes and the same log
	// line. Close the stream long before that: only the stop can end the turn.
	limit := time.AfterFunc(holdTime/4, func() { resp.Body.Close() })
	defer limit.Stop()
	cursorAppend(t, base, "run-h", pb(field{4, []byte{}}), false)
	rest := readEnvelopes(t, resp.Body, 3)
	if !bytes.Equal(rest[0], cursorCheckpoint) || !bytes.Equal(rest[1], cursorTurnEnded) || rest[2] != nil {
		t.Errorf("end of the turn: %x", rest)
	}
	if log, _ := os.ReadFile(logPath); !strings.Contains(string(log), "hold ended") {
		t.Errorf("log: %s", log)
	}
}

// The client can open a second stream for a run (fact 78). The second
// stream gets the message, and the first stream ends.
func TestCursorSecondStreamTakesTheRun(t *testing.T) {
	base, _, logPath, _ := start(t, "cursor")
	run := envelope(pb(field{1, "run-s"}), 0)
	first := cursorOpen(t, base, run)
	second := cursorOpen(t, base, run)
	cursorAppend(t, base, "run-s", cursorMessage("Hello", ""), false)
	rest := readEnvelopes(t, second.Body, 4)
	if text, _ := pbGet(rest[0], 1, 1, 1); string(text) != Text {
		t.Errorf("text: %x", rest[0])
	}
	// The first stream can only see that it is old when a message arrives.
	cursorAppend(t, base, "run-s", cursorMessage("Hello", ""), false)
	if b, err := io.ReadAll(first.Body); err != nil || len(b) != 0 {
		t.Errorf("the first stream got %x %v", b, err)
	}
	if log, _ := os.ReadFile(logPath); !strings.Contains(string(log), "RunSSE replaced") {
		t.Errorf("log: %s", log)
	}
}

// Each input of a client gives fields or an error, never a panic, and no
// field is longer than the input.
func FuzzPbFields(f *testing.F) {
	for _, b := range [][]byte{
		cursorMessage("Hello", "/work/example"), cursorShell("/work/example"),
		{0x0a, 0x05, 'a'}, {0x09, 1, 2, 3, 4, 5, 6, 7, 8}, {0x0d, 1, 2, 3, 4}, {0x0d, 1},
		{0x0a, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01},
		bytes.Repeat([]byte{0xff}, 11),
	} {
		f.Add(b)
	}
	f.Fuzz(func(t *testing.T, b []byte) {
		fields, err := pbFields(b)
		if err != nil && fields != nil {
			t.Errorf("fields with an error: %v", fields)
		}
		n := 0
		for _, x := range fields {
			n += len(x.bytes)
		}
		if n > len(b) {
			t.Errorf("%d bytes of fields from %d bytes", n, len(b))
		}
		pbGet(b, 1, 2, 1, 1, 1)
	})
}

func FuzzUnenvelope(f *testing.F) {
	f.Add(envelope([]byte("a"), 0))
	f.Add(append(envelope(gz(f, []byte("a")), 1), envelope([]byte("b"), 0)...))
	f.Add(envelope([]byte("not gzip"), 1))
	f.Add([]byte{0, 0xff, 0xff, 0xff, 0xff, 'a'})
	f.Add([]byte{0, 0, 0})
	f.Fuzz(func(t *testing.T, b []byte) {
		if got := unenvelope(b); len(got) > len(b)/5 {
			t.Errorf("%d messages from %d bytes", len(got), len(b))
		}
	})
}
