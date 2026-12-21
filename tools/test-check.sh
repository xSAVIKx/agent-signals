#!/bin/sh
# Test tools/check.sh in a temporary repository with small checks, and test
# that a workflow runs each test script of tools/.
# Run: sh tools/test-check.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
fail=0
ok() { echo "pass: $1"; }
bad() { echo "fail: $1"; fail=1; }

mkdir "$tmp/tools"
cp "$root/tools/check.sh" "$tmp/tools/"
for s in sync-go-data sync-python-data; do echo 'exit 0' >"$tmp/tools/$s.sh"; done
echo 'echo fine' >"$tmp/tools/test-good.sh"
echo 'echo "the reason"; exit 1' >"$tmp/tools/test-bad.sh"
echo 'print("fine")' >"$tmp/tools/test-python.py"
echo 'exit 1' >"$tmp/tools/test-agent-kit.sh"
run() { sh "$tmp/tools/check.sh" "$@" >"$tmp/out" 2>&1; }
# want NAME STATUS WANTED PATTERN
want() {
  if [ "$2" = "$3" ] && grep -q "$4" "$tmp/out"; then ok "$1"; else bad "$1: exit $2"; sed 's/^/  out: /' "$tmp/out"; fi
}

run test-good test-python
want "exit 0 when each check passes" $? 0 '^ok    test-python '
run test-good test-bad
want "exit 1 when a check fails" $? 1 '^FAIL  test-bad '
if grep -q '^the reason$' "$tmp/out"; then ok "the output of the failed check"; else bad "the output of the failed check"; fi
run no-such
want "exit 2 for a bad name" $? 2 'no check with the name no-such'
run --list
want "a new test script is a check" $? 0 '^test-good$'
if grep -q '^test-agent-kit$' "$tmp/out"; then bad "the kit tests are not in the list"; else ok "the kit tests are not in the list"; fi
echo 'exit 3' >"$tmp/tools/sync-go-data.sh"
run test-good
want "exit 1 when a sync script fails" $? 1 '^FAIL  sync-go-data$'

# A test script that no workflow runs is a test that nobody runs.
# The orchestrator test counts too: CI runs its self-test.
for f in "$root"/tools/test-*.sh "$root"/tools/test-*.py; do
  f=tools/${f##*/}
  if grep -qF "$f" "$root"/.github/workflows/*.yml; then ok "a workflow runs $f"; else bad "a workflow runs $f"; fi
done
exit "$fail"
