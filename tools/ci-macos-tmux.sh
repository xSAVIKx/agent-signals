#!/bin/sh
# Install tmux on a macOS CI runner. On arm64, Homebrew installs a bottle.
# On x86_64, Homebrew has no bottles since September 2026 and builds tmux
# and its dependencies from source, which took more than 38 min on
# 2026-12-10. So on x86_64 this script builds tmux, libevent and utf8proc
# from release archives with fixed SHA-256 sums. It installs tmux to
# /usr/local/bin, the folder of Homebrew on x86_64, which is in PATH. A
# path outside the home folder keeps the "tool: tmux" line of kit doctor
# the same as with Homebrew.
# With CI_TMUX_CACHE=DIR, the build goes to DIR/tmux too, and the next run
# installs that file when it starts and has the right version.
# Run: sh tools/ci-macos-tmux.sh
set -eu
if command -v tmux >/dev/null; then exit 0; fi
if [ "$(uname -m)" != x86_64 ]; then
  brew install tmux
  exit 0
fi

TMUX_V=3.8
LIBEVENT_V=2.1.13-stable
UTF8PROC_V=2.12.0
TMUX_SHA=e79c699c7e949dccd0a4a125e17b8d1261e311b16979dbc8eb34542f3966d82e
LIBEVENT_SHA=f7e9383b8c0baa81b687e5b5eecc01beefaf1b19b64151d95ed61647fe7a315c
UTF8PROC_SHA=a393fbef160835fb315bc3e91ba8d86f7a73a7cec9e6198b6c60b848b498bfeb

kept=${CI_TMUX_CACHE:+$CI_TMUX_CACHE/tmux}
if [ -n "$kept" ] && [ -x "$kept" ] && [ "$("$kept" -V 2>/dev/null)" = "tmux $TMUX_V" ]; then
  sudo install -m 0755 "$kept" /usr/local/bin/tmux
  echo "$(/usr/local/bin/tmux -V), from the cache"
  exit 0
fi

w=$(mktemp -d)
trap 'rm -rf "${w:?}"' EXIT
dep=$w/dep
mkdir -p "$dep/include" "$dep/lib"
jobs=$(sysctl -n hw.ncpu 2>/dev/null || echo 2)

# Each archive is smaller than 2 MB. On 2026-12-22 one job stayed 43 min in
# this script, and in one job the DNS did not work for some seconds. So each
# try has a time limit, and the tries go on for more than one minute.
get() { # URL SHA256 FILE
  curl -fsSL --connect-timeout 20 --max-time 90 --retry 5 --retry-delay 15 --retry-all-errors -o "$w/$3" "$1"
  echo "$2  $w/$3" | shasum -a 256 -c - >/dev/null || { echo "ci-macos-tmux: bad SHA-256 sum of $1" >&2; exit 1; }
  tar -xzf "$w/$3" -C "$w"
}

get "https://github.com/JuliaStrings/utf8proc/releases/download/v$UTF8PROC_V/utf8proc-$UTF8PROC_V.tar.gz" \
  "$UTF8PROC_SHA" utf8proc.tar.gz
(cd "$w/utf8proc-$UTF8PROC_V" && cc -O2 -c utf8proc.c -o utf8proc.o && ar rcs "$dep/lib/libutf8proc.a" utf8proc.o &&
  cp utf8proc.h "$dep/include/")

get "https://github.com/libevent/libevent/releases/download/release-$LIBEVENT_V/libevent-$LIBEVENT_V.tar.gz" \
  "$LIBEVENT_SHA" libevent.tar.gz
(cd "$w/libevent-$LIBEVENT_V" && ./configure -q --prefix="$dep" --disable-shared --disable-openssl \
  --disable-samples --disable-libevent-regress && make -s -j"$jobs" && make -s install) >"$w/libevent.log" 2>&1 ||
  { tail -40 "$w/libevent.log" >&2; exit 1; }

get "https://github.com/tmux/tmux/releases/download/$TMUX_V/tmux-$TMUX_V.tar.gz" "$TMUX_SHA" tmux.tar.gz
(cd "$w/tmux-$TMUX_V" && PKG_CONFIG=false CPPFLAGS="-I$dep/include" LDFLAGS="-L$dep/lib" \
  ./configure -q --enable-utf8proc --disable-jemalloc && make -s -j"$jobs") >"$w/tmux.log" 2>&1 ||
  { tail -40 "$w/tmux.log" >&2; exit 1; }
sudo install -m 0755 "$w/tmux-$TMUX_V/tmux" /usr/local/bin/tmux
/usr/local/bin/tmux -V
if [ -n "$kept" ]; then
  mkdir -p "$CI_TMUX_CACHE"
  cp "$w/tmux-$TMUX_V/tmux" "$kept"
fi
