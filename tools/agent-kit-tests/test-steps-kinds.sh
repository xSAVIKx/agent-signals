# shellcheck shell=sh
# The kinds of the test-session steps (interrupt, new-chat, resume) with
# the stub agent, and the cases of an agent that ends, loses the prompt or
# has no measured screens. test-steps.sh has the main cases.
. "$ROOT/tools/agent-kit-tests/lib.sh"
. "$ROOT/tools/agent-kit-tests/core-lib.sh"
. "$ROOT/tools/agent-kit-tests/steps-lib.sh"

kitx start --out "$D" >"$T/log" 2>&1
expect_code "kit start exits 0" 0 $?
run=$(run_of "$D")
ran=$(last_backend)
[ -n "$ran" ] || echo "skip: no backend tool"

if [ -n "$ran" ]; then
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

  # The same stream with slow screen reads: 4 reads of 2 s do not fit in the
  # limit of 4 s. On macos-26-intel, a step failed with no-busy in this way
  # (2026-12-22).
  (WATCH=4 && AGENT_SIGNALS_SLOW_READ=2000 && export WATCH AGENT_SIGNALS_SLOW_READ && kitx step "interrupt-claude@$ran") >"$T/step" 2>&1
  expect_code "slow stream: the step exits 0" 0 $?
  expect_line "slow stream: the screen changes saw it" "busy: seen by screen changes$" "$T/step"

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
