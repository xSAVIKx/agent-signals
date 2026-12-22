# shellcheck shell=sh
# The test-session steps (probes/agent/steps/session-step.sh) with the stub
# agent as a fake claude, on each backend whose tool is installed. A
# backend whose tool is missing prints "skip:" and its cases do not run.
# test-steps-watch.sh and test-steps-kinds.sh have more cases, in files of
# their own, so that the runner can run them at the same time.
. "$ROOT/tools/agent-kit-tests/lib.sh"
. "$ROOT/tools/agent-kit-tests/core-lib.sh"
. "$ROOT/tools/agent-kit-tests/steps-lib.sh"

# A claude process that the kit did not start. The step must not count it.
HOME=$H "$T/other/claude" &
other=$!
bg_pid "$other"

kitx start --out "$D" >"$T/log" 2>&1
expect_code "kit start exits 0" 0 $?
run=$(run_of "$D")

# The steps are in the plan now: their scripts exist.
kitx plan >"$T/plan" 2>&1
for via in tmux pty; do
  have "$via" || continue
  expect_line "the plan lists permission-claude@$via" "^step: permission-claude@$via needs=login " "$T/plan"
done

ran=
for via in tmux pty; do
  if ! have "$via"; then
    echo "skip: $via: the backend tool is missing"
    continue
  fi
  ran=$via
  # test_permission_step_on_<via>. The stub asks the trust question
  # first, so that the step uses the "pre" pairs of steps.tsv.
  stub_set STUB_TRUST=yes
  t0=$(date +%s)
  kitx step "permission-claude@$via" >"$T/step" 2>&1
  rc=$?
  t1=$(date +%s)
  expect_code "$via: the permission step exits 0" 0 "$rc"
  expect_line "$via: the permission step is ok" "^step: permission-claude@$via ok$" "$T/step"
  expect_line "$via: the step prints its stages" "^kit: permission-claude@$via: wait for the dialog|^kit: permission-claude@$via: send the prompt" "$T/step"
  f=$run/$(last_file)
  case $f in
    *-permission-claude@"$via".txt) pass "$via: the step file has its name" ;;
    *) fail "$via: the step file has its name" "$f" ;;
  esac
  expect_line "$via: the file has the idle screen" '^################ screen: idle$' "$f"
  expect_line "$via: the file has the dialog screen" '^################ screen: dialog$' "$f"
  expect_line "$via: the file has the after screen" '^################ screen: after$' "$f"
  expect_line "$via: the dialog screen shows the dialog" '^Do you want to create agent-signals-test\.txt\?$' "$f"
  expect_line "$via: the answer Escape closed the dialog" '^no file$' "$f"
  expect_line "$via: the step answered the trust question" 'pre answer [0-9]+: Down' "$f"
  expect_line "$via: the file has the guided step" '^agent-signals guided step: permission, ' "$f"
  expect_line "$via: the watch counts only the session agent" '^processes: claude=1$' "$f"
  expect_no_line "$via: the watch does not count the other claude" "^claude +$other " "$f"
  expect_no_line "$via: the watch does not count the orchestrator" '^claude +[0-9]+ .*/orch/claude' "$f"
  expect_line "$via: the step file has the session pid" '^claude +[0-9]+ ' "$f"
  # The watch ends before the session stops, and it ends early.
  section "$f" '^processes after the step:' '^### 1\.' >"$T/sec"
  expect_line "$via: the session runs in the after snapshot" '^claude +[0-9]+ ' "$T/sec"
  expect_line "$via: the stop file ended the watch" '^watch: the stop file ended the watch' "$f"
  section "$f" '^### 1\.' '^### 2\.' >"$T/sec"
  # The scrub hides the file name. stub-work.txt has 5 bytes.
  expect_line "$via: section 1 has the file of the agent in the work folder" '^claude 5 /work/example' "$T/sec"
  grep -Eq '^claude 5 /work/example' "$T/sec" || show "$T/sec"
  section "$f" '^### 2\.' '^### 3\.' >"$T/sec"
  expect_line "$via: section 2 has the file that the agent holds open" '^> .*stub\.jsonl' "$T/sec"
  section "$f" '^### 3\.' '^### 4\.' >"$T/sec"
  expect_line "$via: section 3 has a record of the folder that came at the prompt" '^== .*stub\.jsonl \(lines 0 -> 1\)' "$T/sec"
  # The watch sees the dialog: the answer waits for the hold.
  expect_line "$via: the step holds the dialog" 'the dialog shows\. Hold it for 10 s' "$f"
  left=$(pids_run)
  if [ -z "$left" ]; then pass "$via: no pid of pids/ runs after the step"; else fail "$via: no pid of pids/ runs after the step" "$left"; fi
  if [ -d "$run/work/permission-claude-$via" ]; then fail "$via: the work folder is deleted" "it exists"; else pass "$via: the work folder is deleted"; fi
  echo "info: $via: the permission step took $((t1 - t0)) s"
  if [ "$rc" != 0 ]; then show "$T/step"; show "$f"; fi
done

# test_no_dialog_is_not_a_failure: a stub that never shows a dialog.
if [ -n "$ran" ]; then
  # test_agent_error: a usage limit line on the screen makes the step fail
  # with agent-error, not "ok no-dialog". The error must be on the screen
  # before the watch ends. With 4 s, ubuntu-slim (1 vCPU) gave ok once.
  stub_set STUB_DIALOG=error
  WATCH=8 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  rc=$?
  expect_code "agent error: the step exits 1" 1 "$rc"
  if [ "$rc" != 1 ]; then show "$T/step"; show "$run/$(last_file)"; fi
  expect_line "agent error: the step is fail agent-error" "^step: permission-claude@$ran fail agent-error$" "$T/step"
  expect_line "agent error: the log names the line" "the agent shows an error: Error: You've hit your usage limit" "$run/$(last_file)"
  stub_set STUB_DIALOG=auth
  WATCH=8 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_line "login error: the step is fail agent-error" "^step: permission-claude@$ran fail agent-error$" "$T/step"
  expect_line "login error: the log names the line" "the agent shows an error: Error: Authentication error" "$run/$(last_file)"
  stub_set STUB_DIALOG=authtext
  WATCH=4 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_line "login words in an answer: the step is ok no-dialog" "^step: permission-claude@$ran ok no-dialog$" "$T/step"
  stub_set STUB_DIALOG=authmid
  WATCH=4 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_line "login error inside a line: the step is ok no-dialog" "^step: permission-claude@$ran ok no-dialog$" "$T/step"
  stub_set STUB_DIALOG=no
  WATCH=4 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_code "no dialog: the step exits 0" 0 $?
  expect_line "no dialog: the step is ok no-dialog" "^step: permission-claude@$ran ok no-dialog$" "$T/step"
  f=$run/$(last_file)
  expect_line "no dialog: the file keeps the last screen" '^################ screen: last$' "$f"
  expect_line "no dialog: the file has the result" '^result: ok no-dialog$' "$f"
  expect_line "no dialog: the manifest has the reason" "^step	permission-claude	$ran	ok	.*	no-dialog$" "$run/manifest.tsv"

  # A step with no record does not say plain ok.
  stub_set STUB_RECORDS=no
  WATCH=4 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_code "no records: the step exits 0" 0 $?
  expect_line "no records: the step is ok no-records" "^step: permission-claude@$ran ok no-records$" "$T/step"
  # The failed steps of this file have files too. kit check reads them all.
  kitx check >"$T/check" 2>&1
  expect_code "kit check passes after the session steps" 0 $?
  grep '^check: ' "$T/check" | grep -v '^check: ok$' | sed 's/^/  /'
fi

done_tests
