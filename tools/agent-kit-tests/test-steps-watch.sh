# shellcheck shell=sh
# The guided watch of the test-session steps with the stub agent: a busy
# screen at the end, a jump of the clock, a slow machine, and a watch that
# fails. test-steps.sh has the main cases.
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
ran=$(last_backend)
[ -n "$ran" ] || echo "skip: no backend tool"

if [ -n "$ran" ]; then
  # test_busy_at_end: no dialog, but the last screen shows the busy text.
  # The agent still works, so the step is not ok no-dialog.
  stub_set STUB_DIALOG=busy
  (WATCH=4 && export WATCH && kitx step "permission-claude@$ran") >"$T/step" 2>&1
  expect_code "busy at end: the step exits 1" 1 $?
  expect_line "busy at end: the step is fail busy-at-end" "^step: permission-claude@$ran fail busy-at-end$" "$T/step"
  f=$run/$(last_file)
  expect_line "busy at end: the file has the result" '^result: fail busy-at-end$' "$f"
  section "$f" '^################ screen: last$' '^################ ' >"$T/sec"
  expect_line "busy at end: the last screen shows the busy text" 'esc to interrupt' "$T/sec"

  # test_busy_slow_read: each screen read of the busy check starts 2 s
  # later. Conpty reads on windows-11-arm took more than 2 s (Probes run
  # 50523523556). The busy line moves, so the step is still busy-at-end.
  (WATCH=4 && AGENT_SIGNALS_SLOW_READ=2000 && export WATCH AGENT_SIGNALS_SLOW_READ && kitx step "permission-claude@$ran") >"$T/step" 2>&1
  expect_code "slow read: the step exits 1" 1 $?
  expect_line "slow read: the step is fail busy-at-end" "^step: permission-claude@$ran fail busy-at-end$" "$T/step"
  f=$run/$(last_file)
  expect_line "slow read: the log names 2 screen changes" 'the agent is busy \(the screen changed 2 times\)' "$f"

  # test_stale_busy_line: no dialog, and the last screen shows the busy
  # text, but the screen does not change. That is a stale line, as agy
  # 1.5.30 left under conpty on windows-11-arm: the step is ok no-dialog.
  stub_set STUB_DIALOG=stale
  (WATCH=4 && export WATCH && kitx step "permission-claude@$ran") >"$T/step" 2>&1
  expect_code "stale busy line: the step exits 0" 0 $?
  expect_line "stale busy line: the step is ok no-dialog" "^step: permission-claude@$ran ok no-dialog$" "$T/step"
  f=$run/$(last_file)
  expect_line "stale busy line: the log names the stale line" 'the screen did not change in 5 s: a stale line' "$f"

  # test_clock_gap: the first turn of the watch takes 600 s more wall
  # time, as when the machine sleeps. The step fails with clock-gap and
  # gives the size.
  stub_set
  (WATCH=4 && AGENT_SIGNALS_CLOCK_JUMP=600 && export WATCH AGENT_SIGNALS_CLOCK_JUMP && kitx step "permission-claude@$ran") >"$T/step" 2>&1
  expect_code "clock gap: the step exits 1" 1 $?
  expect_line "clock gap: the step is fail clock-gap" "^step: permission-claude@$ran fail clock-gap$" "$T/step"
  f=$run/$(last_file)
  expect_line "clock gap: the file has the result" '^result: fail clock-gap$' "$f"
  expect_line "clock gap: the file gives the size" '^clock gap: a turn of the watch took [0-9]+ s of wall time, at 2 s of counted time \(the guided watch\)$' "$f"
  expect_line "clock gap: the guided step has the gap line" '^watch: clock gap of [0-9]+ s: ' "$f"
  g=$(sed -n 's/^watch: clock gap of \([0-9]*\) s: .*/\1/p' "$f" | head -n 1)
  if [ "${g:-0}" -ge 600 ]; then pass "clock gap: the size holds the jump"; else fail "clock gap: the size holds the jump" "${g:-none}"; fi
  # Without the jump, the same step has no gap.
  (WATCH=4 && export WATCH && kitx step "permission-claude@$ran") >"$T/step" 2>&1
  expect_no_line "no jump: no clock gap" 'clock-gap' "$T/step"
  expect_no_line "no jump: the file has no gap line" '^watch: clock gap' "$run/$(last_file)"

  # test_clock_gap_at_the_end: the wait of the step for the end of the
  # watch takes 100 s more wall time. A bad jump value is ignored.
  (WATCH=4 && AGENT_SIGNALS_CLOCK_JUMP=100 && AGENT_SIGNALS_CLOCK_JUMP_AT=end && export WATCH AGENT_SIGNALS_CLOCK_JUMP AGENT_SIGNALS_CLOCK_JUMP_AT && kitx step "permission-claude@$ran") >"$T/step" 2>&1
  expect_code "end gap: the step exits 1" 1 $?
  expect_line "end gap: the step is fail clock-gap" "^step: permission-claude@$ran fail clock-gap$" "$T/step"
  f=$run/$(last_file)
  expect_line "end gap: the file gives the size" '^clock gap: a turn of the wait for the end of the watch took [0-9]+ s of wall time \(the end of the watch\)$' "$f"
  expect_no_line "end gap: the watch saw no gap" '^watch: clock gap' "$f"
  # test_clock_gap_in_the_snapshot: the "after" snapshot of the watch takes
  # 100 s more wall time. This case failed at random on slow runners with
  # no gap line in the guided part. After that failure, the test prints the
  # log of the step: it shows if the watch ended in time.
  (WATCH=4 && AGENT_SIGNALS_CLOCK_JUMP=100 && AGENT_SIGNALS_CLOCK_JUMP_AT=snapshot && export WATCH AGENT_SIGNALS_CLOCK_JUMP AGENT_SIGNALS_CLOCK_JUMP_AT && kitx step "permission-claude@$ran") >"$T/step" 2>&1
  expect_code "snapshot gap: the step exits 1" 1 $?
  expect_line "snapshot gap: the step is fail clock-gap" "^step: permission-claude@$ran fail clock-gap$" "$T/step"
  f=$run/$(last_file)
  expect_line "snapshot gap: the file gives the size" '^clock gap: the after snapshot of the watch took [0-9]+ s of wall time, at [0-9]+ s of counted time \(the guided watch\)$' "$f"
  expect_line "snapshot gap: the guided step has the gap line" '^watch: clock gap of [0-9]+ s: ' "$f"
  grep -Eq '^watch: clock gap of [0-9]+ s: ' "$f" || sed -n '/^################ log$/,$p' "$f" | sed 's/^/  log| /'
  (WATCH=4 && AGENT_SIGNALS_CLOCK_JUMP=9x && AGENT_SIGNALS_CLOCK_JUMP_AT=end && export WATCH AGENT_SIGNALS_CLOCK_JUMP AGENT_SIGNALS_CLOCK_JUMP_AT && kitx step "permission-claude@$ran") >"$T/step" 2>&1
  expect_no_line "bad jump: the kit ignores it" 'clock-gap' "$T/step"
  # The failed steps of this file have files too. kit check reads them all.
  kitx check >"$T/check" 2>&1
  expect_code "kit check passes after the session steps" 0 $?
  grep '^check: ' "$T/check" | grep -v '^check: ok$' | sed 's/^/  /'
fi

# test_clock_gap_late and test_slow_machine: the guided watch alone, 10 s,
# on the other claude. The rule is for each turn, so a jump of 65 s at the
# second turn (4 s of counted time) is a gap, as a jump later in the watch.
# A machine where each turn takes 2 s more (fake wall time) is slow, but
# has no gap. The two watches run at the same time.
if [ -n "$ran" ]; then
  echo "$other" >"$T/other.pid"
  guided() {
    (cd "$T" && HOME=$H && AGENT_SIGNALS_CLOCK_JUMP=$2 && AGENT_SIGNALS_CLOCK_JUMP_AT=$3 &&
      export HOME AGENT_SIGNALS_CLOCK_JUMP AGENT_SIGNALS_CLOCK_JUMP_AT &&
      sh "$ROOT/probes/run.sh" --guided permission claude --wait 10 --pids "$T/other.pid" --out "$T/$1.txt") </dev/null >"$T/$1.log" 2>&1
  }
  guided late 65 4 &
  g1=$!
  bg_pid "$g1"
  guided slow 2 each &
  g2=$!
  bg_pid "$g2"
  wait "$g1"
  wait "$g2"
  expect_line "late gap: the watch prints the gap at once" '^kit: clock gap: a turn of the watch took [0-9]+ s of wall time, at 4 s of counted time$' "$T/late.log"
  g=$(sed -n 's/^watch: clock gap of \([0-9]*\) s: .*/\1/p' "$T/late.txt" | head -n 1)
  if [ "${g:-0}" -ge 65 ]; then pass "late gap: the file has the size"; else fail "late gap: the file has the size" "${g:-none}"; fi
  expect_no_line "slow machine: no gap line" 'clock gap' "$T/slow.log"
  expect_no_line "slow machine: no gap in the file" '^watch: clock gap' "$T/slow.txt"
  expect_line "slow machine: the watch ran to its end" '^### 1\. ' "$T/slow.txt"
fi

# A watch that fails is a failure. The fake run.sh of a kit copy prints the
# start line, and then does what its mode says.
if [ -n "$ran" ]; then
  kit_copy "$T/kw"
  cat >"$T/kw/probes/run.sh" <<'EOF'
#!/bin/sh
echo "kit: watch starts, 1 s"
case $(cat "$WATCH_MODE") in
  hang) while :; do sleep 1; done ;;
  exit) exit 1 ;;
esac
exit 0
EOF
  export WATCH_MODE="$T/watch-mode"
  stub_set
  for m in hang:watch-timeout exit:watch-exit-1 nofile:no-guided; do
    echo "${m%:*}" >"$WATCH_MODE"
    KITSH=$T/kw/probes/agent/kit.sh WATCH=2 kitx step "permission-claude@$ran" >"$T/step" 2>&1
    expect_code "watch ${m%:*}: the step exits 1" 1 $?
    expect_line "watch ${m%:*}: the step is fail ${m#*:}" "^step: permission-claude@$ran fail ${m#*:}$" "$T/step"
  done
fi

done_tests
