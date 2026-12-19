# shellcheck shell=sh
# The permission step with unsent text (a prompt with @UNSENT@, the row
# unsent-claude-manual), with the stub agent as a fake claude on one
# backend (tmux, else pty). The stub logs each key. The step must type the
# prompt and Enter, then the unsent text with no Enter, then Enter after
# the hold of the dialog, then the answer. The step file must have the
# screens "unsent text" and "after Enter". The rows shell-claude-manual and
# interrupt-claude-no-verbs must be in the plan. lib.sh fails the test when
# a process of the test stays, and deletes $T.
. "$ROOT/tools/agent-kit-tests/lib.sh"
. "$ROOT/tools/agent-kit-tests/core-lib.sh"
. "$ROOT/tools/agent-kit-tests/steps-lib.sh"

via=
for v in tmux pty; do
  if have "$v"; then via=$v; break; fi
done
if [ -z "$via" ]; then
  echo "skip: the unsent text test: no tmux and no pty backend"
  done_tests
fi

kitx start --out "$D" >"$T/log" 2>&1
expect_code "kit start exits 0" 0 $?
run=$(run_of "$D")

kitx plan >"$T/plan" 2>&1
expect_line "the plan lists unsent-claude-manual@$via" "^step: unsent-claude-manual@$via needs=login " "$T/plan"
expect_line "the plan lists shell-claude-manual@$via" "^step: shell-claude-manual@$via needs=login " "$T/plan"
expect_line "the plan lists interrupt-claude-no-verbs@$via" "^step: interrupt-claude-no-verbs@$via needs=login " "$T/plan"
expect_no_line "the plan has no unsent step on a Windows backend" '^step: unsent-claude-manual@(conpty|psmux) ' "$T/plan"

stub_set "STUB_LOG=$T/keys"
WATCH=4 kitx step "unsent-claude-manual@$via" >"$T/step" 2>&1
expect_code "the unsent step exits 0" 0 $?
expect_line "the unsent step is ok" "^step: unsent-claude-manual@$via ok" "$T/step"
grep -q "^step: unsent-claude-manual@$via ok" "$T/step" || show "$T/step"
expect_line "the step says that it types the unsent text" "^kit: unsent-claude-manual@$via: type the unsent text, with no Enter" "$T/step"
expect_line "the step says that it sends Enter for the text" "^kit: unsent-claude-manual@$via: send Enter for the unsent text" "$T/step"

f=$run/$(last_file)
expect_line "the step file has the screen unsent text" '^################ screen: unsent text$' "$f"
expect_line "the step file has the screen dialog" '^################ screen: dialog$' "$f"
expect_line "the step file has the screen after Enter" '^################ screen: after Enter$' "$f"
# The order of the screens: unsent text, dialog, after Enter, after.
grep '^################ screen: ' "$f" | sed 's/^################ screen: //' | tr '\n' '|' >"$T/order"
case $(cat "$T/order") in
  *"unsent text|dialog|after Enter|after|") pass "the screens are in the order of the stages" ;;
  *) fail "the screens are in the order of the stages" "$(cat "$T/order")" ;;
esac
expect_no_line "the prompt of the stub holds no @UNSENT@" '@UNSENT@' "$f"
# The log names the keys in the order that the step sends them.
sed -n '/^################ log$/,$p' "$f" | grep -E 'send Enter for the unsent text|send: Escape' | tr '\n' '|' >"$T/logorder"
case $(cat "$T/logorder") in
  *"send Enter for the unsent text|"*"send: Escape|") pass "the log names the Enter before the answer" ;;
  *) fail "the log names the Enter before the answer" "$(cat "$T/logorder")" ;;
esac

# The keys of the stub: the prompt ends with "." and Enter, then the
# unsent text comes, then Enter, then Escape. The stub logs one line for
# each key.
if [ -f "$T/keys" ]; then
  awk '
    $0 == "key Enter" { k = k "E"; next }
    $0 == "key Escape" { k = k "X"; next }
    /^char / { c = substr($0, 6); t = t c; if (c == ".") k = k "." ; next }
    END { print k; print t }' "$T/keys" >"$T/seq"
  seq=$(sed -n 1p "$T/seq")
  text=$(sed -n 2p "$T/seq")
  case $seq in
    *.E*.EX*) pass "the keys are the prompt, Enter, the text, Enter, then Escape" ;;
    *) fail "the keys are the prompt, Enter, the text, Enter, then Escape" "$seq" ;;
  esac
  case $text in
    *"touch agent-signals-test.txt.This text waits in the box."*) pass "the stub got the unsent text after the prompt" ;;
    *) fail "the stub got the unsent text after the prompt" "$text" ;;
  esac
else
  fail "the stub logs the keys" "no file $T/keys"
fi
if [ -z "$(pids_run)" ]; then pass "no pid of the run stays"; else fail "no pid of the run stays" "$(pids_run | tr '\n' ' ')"; fi

done_tests
