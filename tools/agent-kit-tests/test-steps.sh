# shellcheck shell=sh
# The test-session steps (probes/agent/steps/session-step.sh) with the stub
# agent as a fake claude, on each backend whose tool is installed. A
# backend whose tool is missing prints "skip:" and its cases do not run.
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

  # With --files-of-pids, the watch does not walk ~/.claude/projects: a
  # fake find logs its folders.
  real_find=$(command -v find)
  cat >"$B/find" <<EOF
#!/bin/sh
echo "\$1" >>"$T/find.log"
exec "$real_find" "\$@"
EOF
  chmod +x "$B/find"
  stub_set
  WATCH=4 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_code "no tree walk: the step exits 0" 0 $?
  rm -f "$B/find"
  expect_line "no tree walk: the watch reads its scope" '/work/permission-claude-' "$T/find.log"
  expect_no_line "no tree walk: the watch does not read all projects" '/\.claude/projects$' "$T/find.log"

  # A real welcome box: the screen shows no display name or organisation.
  cp "$H/.claude.json" "$T/claude.json"
  echo '{"oauthAccount": {"displayName": "Alice Example", "organizationName": "Acme Corp"}}' >"$H/.claude.json"
  stub_set 'STUB_WELCOME="Acme Corp"'
  WATCH=4 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_code "welcome box: the step exits 0" 0 $?
  f=$run/$(last_file)
  expect_no_line "welcome box: the organisation is not in the file" 'Acme Corp' "$f"
  expect_line "welcome box: the line is blank" '^<blanked by the kit>$' "$f"
  expect_line "welcome box: the file says so" '^screens: the kit blanks each welcome box line' "$f"
  cp "$T/claude.json" "$H/.claude.json"

  # An agent that ends is a failure. After C-c at the prompt, no dialog
  # can come.
  stub_set STUB_EXIT=yes
  WATCH=4 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_code "agent ended: the step exits 1" 1 $?
  expect_line "agent ended: the step is fail agent-ended" "^step: permission-claude@$ran fail agent-ended$" "$T/step"

  # A missed busy screen is a failure: no-dialog is only for permission.
  stub_set STUB_BUSY=no
  WATCH=4 kitx step "interrupt-claude@$ran" >"$T/step" 2>&1
  expect_code "no busy: the step exits 1" 1 $?
  expect_line "no busy: the step is fail no-busy" "^step: interrupt-claude@$ran fail no-busy$" "$T/step"

  # A busy line that shows only for 2.5 s after Enter, as Codex draws it
  # when the answer text starts at once: the step sees it. A step that
  # sleeps 2 s after the send looks first at 3 s or later, and misses it.
  stub_set STUB_BUSY=brief
  WATCH=4 kitx step "interrupt-claude@$ran" >"$T/step" 2>&1
  expect_code "brief busy: the step exits 0" 0 $?
  expect_line "brief busy: the step is ok" "^step: interrupt-claude@$ran ok$" "$T/step"
  expect_line "brief busy: the busy regex saw it" "busy: seen by the busy regex$" "$T/step"

  # No busy line at all, only answer text that grows, as Codex 0.167.2
  # drew it on a real model: the screen changes show the busy turn.
  stub_set STUB_BUSY=stream
  WATCH=4 kitx step "interrupt-claude@$ran" >"$T/step" 2>&1
  expect_code "stream: the step exits 0" 0 $?
  expect_line "stream: the step is ok" "^step: interrupt-claude@$ran ok$" "$T/step"
  expect_line "stream: the screen changes saw it" "busy: seen by screen changes$" "$T/step"
  f=$run/$(last_file)
  expect_line "stream: the file has the busy screen" '^################ screen: busy$' "$f"
  expect_line "stream: Escape ended the stream" '^interrupted$' "$f"

  # new-chat needs a screen with no prompt text.
  stub_set STUB_KEEP=yes
  WATCH=4 kitx step "new-chat-claude@$ran" >"$T/step" 2>&1
  expect_code "prompt stays: the step exits 1" 1 $?
  expect_line "prompt stays: the step is fail prompt-on-screen" "^step: new-chat-claude@$ran fail prompt-on-screen$" "$T/step"

  # A box that loses the text: the step clears it and types again, one time.
  stub_set STUB_LOSE=30 "STUB_LOG=$T/lose.log"
  rm -f "$T/lose.log"
  WATCH=8 kitx step "permission-claude@$ran" >"$T/step" 2>&1
  expect_code "a lost prompt: the step exits 0" 0 $?
  f=$(ls -t "$(run_of "$D")"/*permission-claude* | head -n 1)
  expect_line "a lost prompt: the log says so" 'the prompt is not on the screen' "$f"
  expect_no_line "a lost prompt: no step ends with no dialog" 'no-dialog' "$T/step"

  # The other kinds run with the same script.
  stub_set
  kitx step "new-chat-claude@$ran" >"$T/step" 2>&1
  expect_code "new-chat: the step exits 0" 0 $?
  expect_line "new-chat: the after screen shows the clear" '^cleared$' "$run/$(last_file)"
  kitx step "interrupt-claude@$ran" >"$T/step" 2>&1
  expect_code "interrupt: the step exits 0" 0 $?
  expect_line "interrupt: the file has the busy screen" '^################ screen: busy$' "$run/$(last_file)"
  expect_line "interrupt: Escape stopped the work" '^interrupted$' "$run/$(last_file)"
  # test_prompt_after_a_no_break_space: Claude Code puts a no-break space
  # after its box mark. In the C locale, [[:space:]] does not match it.
  stub_set STUB_NBSP=yes
  (LC_ALL=C && export LC_ALL && kitx step "interrupt-claude@$ran") >"$T/step" 2>&1
  expect_code "no-break space: the step exits 0" 0 $?
  expect_no_line "no-break space: the step sees the prompt" 'the prompt is not on the screen' "$run/$(last_file)"
  stub_set
  kitx step "resume-claude@$ran" >"$T/step" 2>&1
  expect_code "resume: the step exits 0" 0 $?
  expect_line "resume: the new start has the resume argument" '^continued$' "$run/$(last_file)"
  # The failed steps of this file have files too. kit check reads them all.
  kitx check >"$T/check" 2>&1
  expect_code "kit check passes after the session steps" 0 $?
  grep '^check: ' "$T/check" | grep -v '^check: ok$' | sed 's/^/  /'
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

# An agent with no measured screens skips before it starts a session. The
# copy of the kit gives the Cursor permission step no idle regex.
printf '#!/bin/sh\nexit 0\n' >"$B/cursor-agent"
chmod +x "$B/cursor-agent"
kit_copy "$T/ku"
awk -F '\t' 'BEGIN { OFS = "\t" } /^name\t/ { for (i = 1; i <= NF; i++) if ($i == "idle_regex") c = i }
  c && $1 == "permission-cursor-agent" { $c = "-" } { print }' "$ROOT/probes/agent/steps.tsv" >"$T/ku/probes/agent/steps.tsv"
KITSH=$T/ku/probes/agent/kit.sh kitx step permission-cursor-agent@tmux >"$T/step" 2>&1
expect_code "unmeasured: the step skips" 3 $?
expect_line "unmeasured: the reason is unmeasured" '^step: permission-cursor-agent@tmux skip unmeasured$' "$T/step"

# The new options of the guided step.
sh "$ROOT/probes/run.sh" --guided permission claude --scope-new relative/path >"$T/o" 2>&1 </dev/null
expect_code "--scope-new with a relative path is bad use" 2 $?
expect_line "--scope-new names the reason" "needs an absolute path" "$T/o"
sh "$ROOT/probes/run.sh" --guided permission claude --stop-file >"$T/o" 2>&1 </dev/null
expect_code "--stop-file with no file is bad use" 2 $?
expect_line "--stop-file names the reason" "needs a file" "$T/o"

# A backend that is not for this OS skips.
kitx step permission-claude@psmux >"$T/step" 2>&1
expect_code "psmux on Unix skips" 3 $?
expect_line "psmux on Unix prints skip" '^step: permission-claude@psmux skip ' "$T/step"

done_tests
