#!/bin/sh
# Test tools/check-links.py in a temporary git repository:
#   good  each relative link resolves, and the skipped links are ignored
#   bad   two broken links, one inline and one reference definition
# Run: sh tools/test-check-links.sh
set -eu
dir=$(cd "$(dirname "$0")" && pwd)
script=$dir/check-links.py
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

ok() { echo "pass: $1"; }
bad() { echo "fail: $1"; fail=1; }

repo=$tmp/repo
mkdir -p "$repo/docs" "$repo/go/data" "$repo/sub"
git -C "$repo" init -q

cat >"$repo/README.md" <<'EOF'
# Demo

See [the format](docs/format.md#screens), [the folder](sub/) and
![a picture](docs/a%20b.txt "title").
The [root link](/docs/format.md) and [a reference][ref] resolve.
Skip [the web](https://example.com/x), [mail](mailto:a@example.com),
[an anchor](#demo) and `[code](missing.md)`.

```
[fenced](missing.md)
```

[ref]: <docs/format.md>
EOF
printf '# Format\n\nBack to the [readme](../README.md).\n' >"$repo/docs/format.md"
printf 'text\n' >"$repo/docs/a b.txt"
printf 'text\n' >"$repo/sub/file.txt"
# Not read: the data copies and the changelog.
printf '[broken](missing.md)\n' >"$repo/go/data/copy.md"
printf '[broken](missing.md)\n' >"$repo/CHANGELOG.md"
# Not tracked: a link to this file is broken.
printf 'text\n' >"$repo/untracked.md"
git -C "$repo" add README.md docs sub go CHANGELOG.md

if python3 -I "$script" --root "$repo" >"$tmp/good.out" 2>&1 &&
  grep -q '^checked 6 relative links, 0 broken$' "$tmp/good.out"; then
  ok "good"
else
  bad "good"
  sed 's/^/  /' "$tmp/good.out"
fi

printf '\nSee [the file](untracked.md).\n\n[gone]: docs/gone.md\n' >>"$repo/docs/format.md"
git -C "$repo" add docs/format.md

if python3 -I "$script" --root "$repo" >"$tmp/bad.out" 2>&1; then
  bad "bad: exit status 0"
  sed 's/^/  /' "$tmp/bad.out"
elif grep -q '^docs/format.md:5: broken link: untracked.md$' "$tmp/bad.out" &&
  grep -q '^docs/format.md:7: broken link: docs/gone.md$' "$tmp/bad.out" &&
  grep -q '^checked 8 relative links, 2 broken$' "$tmp/bad.out"; then
  ok "bad"
else
  bad "bad: output"
  sed 's/^/  /' "$tmp/bad.out"
fi

exit "$fail"
