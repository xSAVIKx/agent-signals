# shellcheck shell=sh
# The helpers of lib.sh: a failed text check shows the text.
. "$ROOT/tools/agent-kit-tests/lib.sh"

cat >"$T/case" <<'CASE'
. "$ROOT/tools/agent-kit-tests/lib.sh"
printf 'alpha\nbeta\n' >"$T/text"
: >"$T/empty"
expect_line "good" '^beta$' "$T/text"
expect_line "bad" '^gamma$' "$T/text"
expect_line "empty" '^gamma$' "$T/empty"
expect_no_line "not wanted" '^be' "$T/text"
done_tests
CASE
ROOT=$ROOT sh "$T/case" >"$T/out" 2>&1
expect_code "a failed check exits 1" 1 $?
cat >"$T/want" <<'WANT'
pass: good
fail: bad: no line matches: ^gamma$
  | alpha
  | beta
fail: empty: no line matches: ^gamma$
  | (no text in the file)
fail: not wanted: a line matches: ^be
  | 2:beta
WANT
if cmp -s "$T/want" "$T/out"; then pass "a failed check shows the text"; else fail "a failed check shows the text" "$(cat "$T/out")"; fi
done_tests
