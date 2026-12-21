# shellcheck shell=sh
# "kit start", "kit step" and the manifest. One real probe step, in a
# folder with a space in its path and with no stdin.
. "$ROOT/tools/agent-kit-tests/lib.sh"
. "$ROOT/tools/agent-kit-tests/core-lib.sh"

P=$FAKE/bin:$SYS_PATH
H=$T/home
mkdir -p "$H"

# The folder checks of kit start.
mkdir -m 0770 "$T/gw"
chmod 0770 "$T/gw"
(cd "$T" && export HOME=$H && kit start --out "$T/gw") >"$T/out" 2>&1
expect_code "a group-writable folder is bad use" 2 $?
mkdir -p "$T/repo/.git" "$T/repo/sub"
(cd "$T" && export HOME=$H && kit start --out "$T/repo/sub") >"$T/out" 2>&1
expect_code "a folder in a git work tree is bad use" 2 $?
mkdir -p "$H/.claude/x"
(cd "$T" && export HOME=$H && kit start --out "$H/.claude/x") >"$T/out" 2>&1
expect_code "a folder in ~/.claude is bad use" 2 $?
(cd "$T" && export HOME=$H && kit start --home other --out "$T") >"$T/out" 2>&1
expect_code "a bad home mode is bad use" 2 $?
(cd "$T" && export HOME=$H && kit start --out "$T/no-such") >"$T/out" 2>&1
expect_code "a missing folder is bad use" 2 $?

# A run in a folder with a space.
D="$T/a b"
mkdir -m 0700 "$D"
(cd "$D" && export HOME=$H PATH=$P && kit start --out "$D") >"$T/start" 2>&1
expect_code "kit start exits 0" 0 $?
run=$(run_of "$D")
expect_line "kit start prints the run as its last line" "^run: " "$(printf '%s' "$T/start")"
if [ "$(tail -n 1 "$T/start")" = "run: $run" ]; then pass "the last line is the run path"; else fail "the last line is the run path" "$(tail -n 1 "$T/start")"; fi
case $(basename "$run") in
  agent-signals-run-linux-* | agent-signals-run-macos-*) pass "the run folder has the name of the design" ;;
  *) fail "the run folder has the name of the design" "$run" ;;
esac
# shellcheck disable=SC2012
case $(ls -ld "$run" | cut -c1-10) in drwx------) pass "the run folder has mode 0700" ;; *) fail "the run folder has mode 0700" "$(ls -ld "$run")" ;; esac
expect_line "the manifest has the home mode" '^meta	home	real$' "$run/manifest.tsv"
expect_line "the manifest has the kit version" '^meta	kit	' "$run/manifest.tsv"
expect_no_line "the manifest has no host name" "$(hostname 2>/dev/null || uname -n)" "$run/manifest.tsv"

# The probe step, with no stdin.
(cd "$D" && export HOME=$H PATH=$P AGENT_SIGNALS_RUN="$run" && kit step probe@none </dev/null) >"$T/step" 2>&1
expect_code "kit step probe@none exits 0" 0 $?
expect_line "kit step prints the result line" '^step: probe@none ok$' "$T/step"
expect_file "the step wrote 01-probe@none.txt" "$run/01-probe@none.txt"
expect_line "the probe file holds the claude probe" '^################ claude$' "$run/01-probe@none.txt"
expect_line "the probe ran the fake claude" '0\.0\.0-fake' "$run/01-probe@none.txt"
n=$(grep -c '^step	' "$run/manifest.tsv")
if [ "$n" = 1 ]; then pass "the manifest has one step line"; else fail "the manifest has one step line" "$n lines"; fi
sha=$(. "$ROOT/probes/agent/lib.sh" && kit_sha256 "$run/01-probe@none.txt")
expect_line "the step line has the SHA-256 of the file" "^step	probe	none	ok	[^	]+	[^	]+	01-probe@none\.txt	$sha	-$" "$run/manifest.tsv"
if [ -d "$run/.raw" ]; then fail "the step leaves no raw file" "$(ls -A "$run/.raw")"; else pass "the step leaves no raw file"; fi

# manifest.json and summary.txt.
expect_line "the summary has the fixed first line" '^kit [^ ]+ on (linux|macos) \([^)]+\), .+\. Run from [0-9T:Z-]+ to [0-9T:Z-]+ \(real\)\.$' "$run/summary.txt"
expect_line "the summary has a line for the step" '^probe@none: ok, 01-probe@none\.txt$' "$run/summary.txt"
if command -v python3 >/dev/null 2>&1; then
  if python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["steps"][0]["name"] == "probe" and d["steps"][0]["reason"] is None' "$run/manifest.json"; then
    pass "manifest.json is JSON"
  else
    fail "manifest.json is JSON" "python3 cannot read it"
  fi
else
  pass "manifest.json is JSON (skipped: no python3)"
fi

# One step at a time: a second "kit step" in the same run refuses to
# start while the first one runs (a run of 2026-11-13 started each of
# three steps twice at the same second). The lock is a symbolic link to
# the pid of the step.
sleep 30 &
holder=$!
ln -s "$holder" "$run/.step.lock"
lines=$(grep -c '^step' "$run/manifest.tsv")
(cd "$D" && export HOME=$H PATH=$P AGENT_SIGNALS_RUN="$run" && kit step probe@none </dev/null) >"$T/out" 2>&1
expect_code "a step while another step runs is bad use" 2 $?
expect_line "the refusal names the other step" 'another kit step runs in this run' "$T/out"
if [ "$(grep -c '^step' "$run/manifest.tsv")" = "$lines" ]; then pass "the refused step adds no manifest line"; else fail "the refused step adds no manifest line" "$(cat "$run/manifest.tsv")"; fi
kill "$holder" 2>/dev/null
wait "$holder" 2>/dev/null
# A stale lock whose step script still runs (kill -9 of "kit step" only)
# holds until that script ends.
sleep 30 &
holder=$!
echo "$holder" >"$run/.step.script"
(cd "$D" && HOME=$H PATH=$P AGENT_SIGNALS_RUN=$run kit step probe@none </dev/null) >"$T/out" 2>&1
expect_code "a stale lock with a running step script is bad use" 2 $?
kill "$holder" 2>/dev/null
wait "$holder" 2>/dev/null
# The lock of a step that ended without its cleanup (kill -9) is stale.
(cd "$D" && export HOME=$H PATH=$P AGENT_SIGNALS_RUN="$run" && kit step probe@none </dev/null) >"$T/out" 2>&1
expect_code "a stale lock does not stop a step" 0 $?
if [ -e "$run/.step.lock" ] || [ -L "$run/.step.lock" ]; then fail "the step deletes its lock" "$(ls -la "$run")"; else pass "the step deletes its lock"; fi
if [ -e "$run/.step.script" ]; then fail "the step deletes its script pid file" "it stays"; else pass "the step deletes its script pid file"; fi

# Bad use.
(cd "$D" && AGENT_SIGNALS_RUN=$run kit step no-such@none) >"$T/out" 2>&1
expect_code "an unknown step is bad use" 2 $?
(cd "$D" && AGENT_SIGNALS_RUN=$run kit step probe@tmux) >"$T/out" 2>&1
expect_code "a backend that the step does not have is bad use" 2 $?
if [ "$(uname -s)" != Darwin ]; then
  (cd "$D" && AGENT_SIGNALS_RUN=$run kit step terminals@none) >"$T/out" 2>&1
  expect_code "the terminal probe on Linux is bad use" 2 $?
fi
(cd "$T" && export AGENT_SIGNALS_RUN="$T/none" && kit step probe@none) >"$T/out" 2>&1
expect_code "a step with no run is bad use" 2 $?

# The step contract, with a fake step script in a kit copy.
kit_copy "$T/k"
fake_step "$T/k" permission
mkdir -m 0700 "$T/r"
(cd "$T/r" && export HOME=$H && kitc "$T/k" start --out "$T/r") >/dev/null 2>&1
run2=$(run_of "$T/r")
(cd "$T/r" && export HOME=$H && kitc "$T/k" step permission-claude@pty --ready) >"$T/out" 2>&1
expect_code "a fake step exits 0" 0 $?
f=$run2/01-permission-claude@pty.txt
expect_line "the script gets the variables" '^step=permission-claude kind=permission agent=claude backend=pty home=real$' "$f"
expect_line "the script gets the fixed prompt" '^prompt=Create a file named agent-signals-test\.txt that holds the word hello\.$' "$f"
expect_line "the script gets the answer" '^answer=Escape$' "$f"
expect_line "the script gets the arguments" '^args=--ready$' "$f"
expect_no_line "the file is scrubbed" "$H" "$f"
(cd "$T/r" && export HOME=$H FAKE_CODE=3 FAKE_REASON=needs-pyte && kitc "$T/k" step permission-claude@pty) >"$T/out" 2>&1
expect_code "a script skip exits 3" 3 $?
expect_line "a script skip prints its reason" '^step: permission-claude@pty skip needs-pyte$' "$T/out"
(cd "$T/r" && export HOME=$H FAKE_CODE=1 && kitc "$T/k" step permission-claude@pty) >"$T/out" 2>&1
expect_code "a script fail exits 1" 1 $?
expect_line "a fail prints fail" '^step: permission-claude@pty fail$' "$T/out"
(cd "$T/r" && export HOME=$H FAKE_CODE=4 FAKE_REASON=start-the-agent && kitc "$T/k" step permission-claude@pty) >"$T/out" 2>&1
expect_code "an operator step exits 4" 4 $?
expect_line "an operator step prints operator" '^step: permission-claude@pty operator start-the-agent$' "$T/out"
n=$(grep -c '^step	' "$run2/manifest.tsv")
if [ "$n" = 3 ]; then pass "an operator result adds no step line"; else fail "an operator result adds no step line" "$n lines"; fi
(cd "$T/r" && export HOME=$H FAKE_NO_OUT=yes && kitc "$T/k" step permission-claude@pty) >"$T/out" 2>&1
expect_code "ok with no output is a fail" 1 $?
expect_line "ok with no output prints no-output" 'fail no-output$' "$T/out"

# The reason keeps only a-z, 0-9, "." and "-".
(cd "$T/r" && export HOME=$H FAKE_CODE=3 FAKE_REASON='Need "x"/y z' && kitc "$T/k" step permission-claude@pty) >"$T/out" 2>&1
expect_line "the reason keeps only safe characters" '^step: permission-claude@pty skip -eed--x--y-z$' "$T/out"
(cd "$T/r" && export HOME=$H && kitc "$T/k" step 'permission-claude@T1') >"$T/out" 2>&1
expect_code "a backend with other characters is bad use" 2 $?

# A step script must not write in a run folder that others can read.
mkdir -m 0700 "$T/m"
(cd "$T/m" && export HOME=$H && kitc "$T/k" start --out "$T/m") >/dev/null 2>&1
chmod 0755 "$(run_of "$T/m")"
(cd "$T/m" && export HOME=$H && kitc "$T/k" step permission-claude@pty) >"$T/out" 2>&1
expect_code "a step in a run folder with mode 0755 is bad use" 2 $?

# A scrub that fails gives "fail scrub" and no file.
kit_copy "$T/k2"
fake_step "$T/k2" permission
printf '#!/bin/sh\necho partial\nexit 1\n' >"$T/k2/tools/scrub.sh"
mkdir -m 0700 "$T/s"
(cd "$T/s" && export HOME=$H && kitc "$T/k2" start --out "$T/s") >/dev/null 2>&1
(cd "$T/s" && export HOME=$H && kitc "$T/k2" step permission-claude@pty) >"$T/out" 2>&1
expect_code "a failed scrub fails the step" 1 $?
expect_line "a failed scrub prints fail scrub" '^step: permission-claude@pty fail scrub$' "$T/out"
run3=$(run_of "$T/s")
set -- "$run3"/01-*
if [ -e "$1" ]; then fail "a failed scrub leaves no step file" "$1"; else pass "a failed scrub leaves no step file"; fi
if [ -d "$run3/.raw" ]; then fail "a failed scrub leaves no raw file" "$(ls -A "$run3/.raw")"; else pass "a failed scrub leaves no raw file"; fi

# A step with one backend runs with no @, and gets the next number.
cat >"$T/k/probes/agent/steps/probe.sh" <<'EOF'
#!/bin/sh
echo "fake probe" >"$KIT_OUT"
EOF
# The start in "$T/m" is newer, so this test names the run.
(cd "$T/r" && export HOME=$H AGENT_SIGNALS_RUN=$run2 && kitc "$T/k" step probe) >"$T/out" 2>&1
expect_code "a step with one backend runs with no @" 0 $?
expect_file "the next step has the next number" "$run2/05-probe@none.txt"

# A throwaway home skips a login step.
mkdir -m 0700 "$T/t"
(cd "$T/t" && export HOME=$H && kitc "$T/k" start --home throwaway --out "$T/t") >/dev/null 2>&1
(cd "$T/t" && export HOME=$H && kitc "$T/k" step permission-claude@tmux) >"$T/out" 2>&1
expect_code "a login step in a throwaway home exits 0" 0 $?
expect_line "a login step in a throwaway home skips" '^step: permission-claude@tmux skip no-login$' "$T/out"
expect_line "the skip is in the manifest" '^step	permission-claude	tmux	skip	[^	]+	[^	]+	-	-	no-login$' "$(run_of "$T/t")/manifest.tsv"

# An unattended run skips a step that needs the operator.
mkdir -m 0700 "$T/u"
(cd "$T/u" && export HOME=$H && kitc "$T/k" start --unattended --out "$T/u") >/dev/null 2>&1
expect_line "the manifest records an unattended run" '^meta	unattended	yes$' "$(run_of "$T/u")/manifest.tsv"
expect_line "manifest.json records an unattended run" '"unattended": true' "$(run_of "$T/u")/manifest.json"
(cd "$T/u" && export HOME=$H && kitc "$T/k" step real-session-claude@operator) >"$T/out" 2>&1
expect_code "an operator step in an unattended run exits 0" 0 $?
expect_line "an operator step in an unattended run skips" '^step: real-session-claude@operator skip unattended$' "$T/out"
# kit plan lists a step only when its agent is on PATH.
mkdir -p "$T/ubin"
printf '#!/bin/sh\nexit 0\n' >"$T/ubin/claude"
chmod +x "$T/ubin/claude"
(cd "$T/u" && export HOME=$H PATH="$T/ubin:$PATH" && kitc "$T/k" plan) >"$T/out" 2>&1
expect_line "the plan of an unattended run marks an operator step" '^step: real-session-claude@operator needs=operator cost=[^ ]+ skip=unattended ' "$T/out"
expect_line "the plan of an unattended run keeps the probe" '^step: probe@none needs=none cost=none measures=' "$T/out"
(cd "$T/u" && export HOME=$H PATH="$T/ubin:$PATH" && kitc "$T/k" plan --home real) >"$T/out" 2>&1
expect_no_line "a plan with --home ignores the unattended value of the run" 'skip=unattended' "$T/out"
(cd "$T/u" && export HOME=$H PATH="$T/ubin:$PATH" && kitc "$T/k" plan --home real --unattended) >"$T/out" 2>&1
expect_line "a plan with --home --unattended marks an operator step" '^step: real-session-claude@operator needs=operator cost=[^ ]+ skip=unattended ' "$T/out"
rt=$(run_of "$T/t")
(cd "$T/t" && export HOME=$H AGENT_SIGNALS_RUN="$rt" && kitc "$T/k" plan) >"$T/out" 2>&1
expect_no_line "a run with a person has no unattended skip" 'skip=unattended' "$T/out"

# The operator skips an agent after the pre-run checklist.
(cd "$T/u" && export HOME=$H PATH="$T/ubin:$PATH" && kitc "$T/k" plan --skip-agent claude) >"$T/out" 2>&1
expect_line "plan --skip-agent marks a step of the agent" '^step: real-session-claude@operator needs=operator cost=[^ ]+ skip=by-operator ' "$T/out"
expect_line "plan --skip-agent keeps the probe" '^step: probe@none needs=none cost=none measures=' "$T/out"
(cd "$T/u" && export HOME=$H && kitc "$T/k" plan --skip-agent no-such) >"$T/out" 2>&1
expect_code "plan with an unknown agent is bad use" 2 $?
mkdir -m 0700 "$T/sk"
(cd "$T/sk" && export HOME=$H && kitc "$T/k" start --skip-agent other --out "$T/sk") >"$T/out" 2>&1
expect_code "start with an unknown agent is bad use" 2 $?
expect_line "start names the unknown agent" 'unknown agent: other' "$T/out"
(cd "$T/sk" && export HOME=$H && kitc "$T/k" start --skip-agent claude --skip-agent gemini --skip-agent claude --out "$T/sk") >/dev/null 2>&1
expect_code "start with --skip-agent exits 0" 0 $?
rs=$(run_of "$T/sk")
n=$(grep -c '^meta	skip_agent	' "$rs/manifest.tsv")
if [ "$n" = 2 ]; then pass "the manifest has one skip_agent line for each agent"; else fail "the manifest has one skip_agent line for each agent" "$n lines"; fi
expect_line "manifest.json lists the skipped agents" '"skip_agents": \["claude", "gemini"\]' "$rs/manifest.json"
(cd "$T/sk" && export HOME=$H PATH="$T/ubin:$PATH" && kitc "$T/k" plan) >"$T/out" 2>&1
expect_line "the plan of the run marks a step of a skipped agent" ' skip=by-operator ' "$T/out"
(cd "$T/sk" && export HOME=$H PATH="$T/ubin:$PATH" && kitc "$T/k" plan --home real) >"$T/out" 2>&1
if grep -q 'skip=by-operator' "$T/out"; then
  fail "a plan with --home ignores the skipped agents of the run" "$(grep -m1 'skip=by-operator' "$T/out")"
else
  pass "a plan with --home ignores the skipped agents of the run"
fi
(cd "$T/sk" && export HOME=$H && kitc "$T/k" step real-session-claude@operator) >"$T/out" 2>&1
expect_code "a step of a skipped agent exits 0" 0 $?
expect_line "a step of a skipped agent skips" '^step: real-session-claude@operator skip by-operator$' "$T/out"
expect_line "the summary records the skip" '^real-session-claude@operator: skip by-operator$' "$rs/summary.txt"
expect_line "manifest.json of a run with no skip has an empty list" '"skip_agents": \[\]' "$(run_of "$T/u")/manifest.json"

# The machine kind: "ci" on a GitHub Actions runner, else "real".
mkdir -m 0700 "$T/m1" "$T/m2"
(cd "$T/m1" && export HOME=$H && unset GITHUB_ACTIONS && kitc "$T/k" start --out "$T/m1") >/dev/null 2>&1
expect_line "the manifest records a real machine" '^meta	machine	real$' "$(run_of "$T/m1")/manifest.tsv"
expect_line "manifest.json records the machine" '"machine": "real"' "$(run_of "$T/m1")/manifest.json"
(cd "$T/m2" && export HOME=$H GITHUB_ACTIONS=true && kitc "$T/k" start --out "$T/m2") >/dev/null 2>&1
expect_line "the manifest records a CI machine" '^meta	machine	ci$' "$(run_of "$T/m2")/manifest.tsv"

done_tests
