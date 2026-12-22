#!/bin/sh
# Test tools/check.sh in a temporary repository with small checks, and test
# that a workflow runs each test script of tools/.
# Run: sh tools/test-check.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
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
run
want "exit 1 when a sync script fails" $? 1 '^FAIL  sync-go-data$'
run test-good
want "no sync for a check that does not read the copies" $? 0 '^ok    test-good '
(CHECK_JOBS=many; export CHECK_JOBS; run test-good)
want "exit 2 for a bad CHECK_JOBS" $? 2 '^bad CHECK_JOBS: many$'
mkdir "$tmp/bin"
printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/xargs"
chmod +x "$tmp/bin/xargs"
(PATH="$tmp/bin:$PATH"; run test-good)
want "exit 1 when xargs starts no check" $? 1 '^FAIL  xargs did not run'

# A signal stops the checks that run, also a process that a check started in
# the background, and removes the temporary folder.
mkdir "$tmp/t"
cat >"$tmp/tools/test-slow.sh" <<EOF
sleep 60 &
echo \$! >"$tmp/slow.pid.new"
mv "$tmp/slow.pid.new" "$tmp/slow.pid"
wait
EOF
TMPDIR=$tmp/t sh "$tmp/tools/check.sh" test-slow >"$tmp/out" 2>&1 &
check=$!
n=0
while [ ! -s "$tmp/slow.pid" ] && [ "$n" -lt 100 ]; do sleep 0.1; n=$((n + 1)); done
kill "$check"
wait "$check"
rc=$?
slow=$(cat "$tmp/slow.pid" 2>/dev/null)
if [ "$rc" = 143 ]; then ok "a signal gives its exit status"; else bad "a signal gives its exit status: exit $rc"; fi
if [ -n "$slow" ] && ! kill -0 "$slow" 2>/dev/null; then
  ok "a signal stops the processes of a check"
else
  bad "a signal stops the processes of a check: pid ${slow:-none}"
  [ -z "$slow" ] || kill "$slow" 2>/dev/null
fi
if [ -z "$(ls -A "$tmp/t")" ]; then ok "a signal removes the temporary folder"; else bad "a signal removes the temporary folder"; fi

# A test script that no workflow runs is a test that nobody runs.
# Only a command counts, not a path filter or a comment.
# The orchestrator test counts too: CI runs its self-test.
for f in "$root"/tools/test-*.sh "$root"/tools/test-*.py; do
  f=tools/${f##*/}
  if grep -qE "^[^#]*(sh|python3 -I) $f( |\$)" "$root"/.github/workflows/*.yml; then ok "a workflow runs $f"; else bad "a workflow runs $f"; fi
done
exit "$fail"
