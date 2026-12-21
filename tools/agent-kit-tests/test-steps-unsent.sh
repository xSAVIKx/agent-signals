# shellcheck shell=sh
# The permission step with unsent text (a prompt with @UNSENT@, the row
# unsent-claude-manual), with the stub agent as a fake claude on one
# backend (tmux, else pty). The stub logs each key. The step must type the
# prompt and Enter, then the unsent text with no Enter, then Enter after
# the hold of the dialog, then the answer. The step file must have the
# screens "unsent text" and "after Enter". With no dialog, the step must
# send no Enter for the text. The rows shell-claude-manual and
# interrupt-claude-no-verbs must be in the plan, and the unsent row only on
# Linux. lib.sh fails the test when a process of the test stays, and
# deletes $T.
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
expect_line "the plan lists shell-claude-manual@$via" "^step: shell-claude-manual@$via needs=login " "$T/plan"
expect_line "the plan lists interrupt-claude-no-verbs@$via" "^step: interrupt-claude-no-verbs@$via needs=login " "$T/plan"
expect_no_line "the plan has no unsent step on a Windows backend" '^step: unsent-claude-manual@(conpty|psmux) ' "$T/plan"
# The unsent row is for Linux only: it was measured on Linux only.
if [ "$(uname -s)" != Linux ]; then
  expect_no_line "the plan has no unsent step on $(uname -s)" '^step: unsent-claude-manual@' "$T/plan"
  done_tests
fi
expect_line "the plan lists unsent-claude-manual@$via" "^step: unsent-claude-manual@$via needs=login " "$T/plan"

# keys_want FILE PROMPT UNSENT: the stub log that the step must give, up to
# the first Escape: each character of PROMPT, Enter, the line "dialog",
# each character of UNSENT, Enter, Escape. With no UNSENT Enter (the
# argument "no-enter"), the text is followed by Escape only.
keys_want() {
  {
    printf '%s' "$2" | awk 'BEGIN { RS = "" } { n = length($0); for (i = 1; i <= n; i++) print "char " substr($0, i, 1) }'
    echo "key Enter"
    [ "$4" = no-dialog ] || echo "dialog"
    printf '%s' "$3" | awk 'BEGIN { RS = "" } { n = length($0); for (i = 1; i <= n; i++) print "char " substr($0, i, 1) }'
    [ "$4" = no-dialog ] || echo "key Enter"
    echo "key Escape"
  } >"$1"
}
# keys_got FILE: the stub log up to the first Escape.
keys_got() { awk '{ print } $0 == "key Escape" { exit }' "$T/keys" >"$1"; }

prompt="Create a file named agent-signals-test.txt with the shell command touch agent-signals-test.txt."
text="This text waits in the box."

stub_set "STUB_LOG=$T/keys" STUB_LOG_DIALOG=yes
rm -f "$T/keys"
WATCH=10 kitx step "unsent-claude-manual@$via" >"$T/step" 2>&1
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

# The keys of the stub, in order: the prompt, Enter, the dialog opens, the
# unsent text, Enter, Escape. An Enter before the dialog, or an Enter
# between the characters of the text, gives another log.
keys_want "$T/keys-want" "$prompt" "$text" dialog
keys_got "$T/keys-got"
if cmp -s "$T/keys-want" "$T/keys-got"; then
  pass "the keys are the prompt, Enter, the dialog, the text, Enter, then Escape"
else
  fail "the keys are the prompt, Enter, the dialog, the text, Enter, then Escape" "$(diff "$T/keys-want" "$T/keys-got" | head -n 6 | tr '\n' ' ')"
fi
# The check finds an Enter that comes before the dialog.
{ sed -n '1,/^key Enter$/p' "$T/keys-want"; echo "key Enter"; sed -n '/^dialog$/,$p' "$T/keys-want"; } >"$T/keys-early"
if cmp -s "$T/keys-want" "$T/keys-early"; then fail "an early Enter gives another log" "same log"; else pass "an early Enter gives another log"; fi

# With no dialog, the step sends no Enter for the unsent text: a busy
# agent would queue it as a second prompt.
stub_set "STUB_LOG=$T/keys" STUB_LOG_DIALOG=yes STUB_DIALOG=no
rm -f "$T/keys"
WATCH=10 kitx step "unsent-claude-manual@$via" >"$T/step" 2>&1
expect_line "no dialog: the step is ok no-dialog" "^step: unsent-claude-manual@$via ok no-dialog$" "$T/step"
expect_line "no dialog: the step says that it sends no Enter" "^kit: unsent-claude-manual@$via: no dialog: send no Enter for the unsent text" "$T/step"
keys_want "$T/keys-want" "$prompt" "$text" no-dialog
keys_got "$T/keys-got"
if cmp -s "$T/keys-want" "$T/keys-got"; then
  pass "no dialog: the keys are the prompt, Enter, the text, then Escape"
else
  fail "no dialog: the keys are the prompt, Enter, the text, then Escape" "$(diff "$T/keys-want" "$T/keys-got" | head -n 6 | tr '\n' ' ')"
fi
expect_no_line "no dialog: the step file has no screen after Enter" '^################ screen: after Enter$' "$run/$(last_file)"

if [ -z "$(pids_run)" ]; then pass "no pid of the run stays"; else fail "no pid of the run stays" "$(pids_run | tr '\n' ' ')"; fi

done_tests
