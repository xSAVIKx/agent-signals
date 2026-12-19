#!/bin/sh
# Test tools/import-run-screens.py with a small run folder that this test
# makes. Run: sh tools/test-import-run-screens.sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -r -- "${T:?}"' EXIT
fail=0
check() { if eval "$2"; then echo "pass: $1"; else echo "fail: $1"; fail=1; fi; }

run=$T/agent-signals-run-linux-20261115T110626Z
mkdir "$run"
printf 'meta\tkit\t0.25.0\nmeta\tos\tlinux\nmeta\tos_version\tUbuntu 24.04\nmeta\thome\treal\n' >"$run/manifest.tsv"
printf '################ claude\nversion: 2.1.300 (Claude Code)\n' >"$run/01-probe@none.txt"

# An ok step: an idle screen with a plan name and a temp folder name, a busy screen with no busy
# line, and a "last" screen (no state).
cat >"$run/02-new-chat-claude@tmux.txt" <<'EOF'
# agent-signals session step: new-chat-claude@tmux
kind: new-chat
agent: claude
result: ok

################ screen: idle

 Claude Code v2.1.325
 Opus 5.5 · Claude Ultra
 /tmp/tmp.AbCdEf1234/work
❯
  ? for shortcuts

################ screen: busy

 Claude Code v2.1.325
 counting

################ screen: last

 Claude Code v2.1.325

################ log
done
EOF
# A failed step: not used.
sed 's/^result: ok/result: fail no-idle/; s/new-chat-claude/permission-claude/' "$run/02-new-chat-claude@tmux.txt" >"$run/03-permission-claude@tmux.txt"

out=$T/out
python3 -I "$root/tools/import-run-screens.py" "$out" "$run" >"$T/log"
check "one screen is proposed" '[ "$(find "$out" -name "*.screen" | wc -l)" -eq 1 ]'
# check() reads s in its eval strings.
export s="$out/claude/idle-new-chat-linux-v2-1-325"
check "the banner version wins over the probe" '[ -f "$s.screen" ]'
check "the screen has 40 lines" '[ "$(wc -l <"$s.screen")" -eq 40 ]'
check "the plan name is replaced" 'grep -q "Claude <plan>" "$s.screen" && ! grep -q "Claude Ultra" "$s.screen"'
check "the temp folder name is replaced" 'grep -q "/tmp/tmp.XXXXXXXXXX/work" "$s.screen"'
check "the edit is recorded" 'grep -q "plan name in the welcome box" "$s.yaml"'
check "the state is IDLE" 'grep -q "^  state: IDLE$" "$s.yaml"'
check "the busy screen with no busy line is dropped" 'grep -q "\"why\": \"no busy line\"" "$out/candidates.json"'
check "the failed step is not used" 'grep -q "\"not ok\": 1" "$out/candidates.json"'
check "a coverage entry is written" 'grep -q "version: 2.1.325" "$out/coverage-claude.yaml"'
# The description comes from the manifest: home real, and no machine line.
check "the description names the home of the run" 'grep -q "(kit 0.25.0, home real, a machine that the run does not name, linux Ubuntu 24.04)" "$s.yaml"'
check "the description names no laptop" '! grep -qi "laptop" "$s.yaml" "$out/coverage-claude.yaml"'
check "the group line names the homes and the machines" 'grep -q "with the home of the operator (home real, a real login and model) on machines that the run does not name" "$s.yaml"'

# A run with a fixture home on a CI runner.
run2=$T/agent-signals-run-linux-20261116T110626Z
mkdir "$run2"
printf 'meta\tkit\t0.31.0\nmeta\tos\tlinux\nmeta\tos_version\tUbuntu 24.04\nmeta\thome\tfixture\nmeta\tmachine\trunner\n' >"$run2/manifest.tsv"
cp "$run/01-probe@none.txt" "$run/02-new-chat-claude@tmux.txt" "$run2/"
out2=$T/out2
python3 -I "$root/tools/import-run-screens.py" "$out2" "$run2" >"$T/log2"
export s2="$out2/claude/idle-new-chat-linux-v2-1-325"
check "a fixture run names its home and machine" 'grep -q "(kit 0.31.0, home fixture, a CI runner, linux Ubuntu 24.04)" "$s2.yaml"'
check "a fixture run does not say home real" '! grep -q "home real" "$s2.yaml" "$out2/coverage-claude.yaml"'
check "the coverage of a fixture run names the fixture home and the runner" 'grep -q "with a fixture home (home fixture, the fake model of the kit) on" "$out2/coverage-claude.yaml" && grep -q "CI runners: linux" "$out2/coverage-claude.yaml"'
# A run with no home line.
run3=$T/agent-signals-run-linux-20261117T110626Z
mkdir "$run3"
printf 'meta\tkit\t0.20.0\nmeta\tos\tlinux\nmeta\tos_version\tUbuntu 24.04\n' >"$run3/manifest.tsv"
cp "$run/01-probe@none.txt" "$run/02-new-chat-claude@tmux.txt" "$run3/"
out3=$T/out3
python3 -I "$root/tools/import-run-screens.py" "$out3" "$run3" >"$T/log3"
export s3="$out3/claude/idle-new-chat-linux-v2-1-325"
check "a run with no home line says home not named" 'grep -q "(kit 0.20.0, home not named, a machine that the run does not name," "$s3.yaml" && ! grep -q "home ?" "$s3.yaml"'
check "the group line of a run with no home line" 'grep -q "with a home that the run does not name on" "$s3.yaml"'
check "candidates.json has no internal list" '! grep -q "all_seen" "$out2/candidates.json"'

# The agent error rule of the kit tests each line of a screen.
# err yes|no TEXT: 0 when the search on TEXT gives the expected result. An
# error of the import or of the search is not 0.
err() {
  python3 -I -c 'import importlib.util, sys
s = importlib.util.spec_from_file_location("imp", sys.argv[1])
m = importlib.util.module_from_spec(s)
s.loader.exec_module(m)
r = m.agent_error_re(sys.argv[2])
sys.exit(0 if bool(r.search(sys.argv[4])) == (sys.argv[3] == "yes") else 1)' "$root/tools/import-run-screens.py" "$root/probes/agent/steps/session-step.sh" "$1" "$2"
}
check "a login error line after other lines is an agent error" 'err yes "$(printf "stub idle\\n  Error: Authentication error")"'
check "a login error inside answer text is not an agent error" 'err no "$(printf "stub idle\\nSee Error: Authentication error in the logs.")"'
check "Authentication failed is an agent error" 'err yes "$(printf "stub idle\\nAuthentication failed")"'
exit "$fail"
