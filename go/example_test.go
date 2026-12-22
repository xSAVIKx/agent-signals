package agentsignals_test

import (
	"bytes"
	"fmt"
	"testing"

	agentsignals "github.com/xSAVIKx/agent-signals/go"
)

// classify is a fake reader. A real tool puts its own classifier here.
func classify(screen []byte) string {
	if bytes.Contains(screen, []byte("Send or clear your message")) {
		return "DIALOG_OVER_BOX"
	}
	if bytes.Contains(screen, []byte("Do you want")) {
		return "PERMISSION"
	}
	return "UNKNOWN"
}

// A table test: each screen of one agent goes to the classifier, and the
// result is compared with the expected state.
func ExampleScreensFor() {
	screens, err := agentsignals.ScreensFor("claude")
	if err != nil {
		fmt.Println(err)
		return
	}
	// In a real test, use t.Run(s.Slug, ...) and t.Errorf for each mismatch.
	// The fake classifier is wrong for most screens, so this example only counts.
	wrong := 0
	for _, s := range screens {
		if classify(s.Bytes) != s.Expect.State {
			wrong++
		}
	}
	fmt.Println(len(screens) > 0, wrong <= len(screens))
	// Output: true true
}

// List the facts. Each fact has a number, a slug, a title and the full text.
func ExampleFacts() {
	facts, err := agentsignals.Facts()
	if err != nil {
		fmt.Println(err)
		return
	}
	first := facts[0]
	fmt.Printf("%d %s\n", first.Number, first.Title)
	// Output: 1 An idle input box must be proved by its frame
}

func TestFakeClassifier(t *testing.T) {
	screens, err := agentsignals.ScreensFor("claude")
	if err != nil {
		t.Fatal(err)
	}
	for _, s := range screens {
		t.Run(s.Slug, func(t *testing.T) {
			if s.KnownFalsePositive {
				t.Skip(s.KnownFalsePositiveReason)
			}
			got := classify(s.Bytes)
			// The fake classifier knows only two states. A real one must match all.
			if got != "UNKNOWN" && s.Expect.State != got {
				t.Errorf("classified %s as %s, want %s", s.Slug, got, s.Expect.State)
			}
		})
	}
}
