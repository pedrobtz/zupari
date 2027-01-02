#!/bin/sh
# The checks that need each operating system, run by platforms.yaml as
#   bash tools/ci/platform.sh <ubuntu|macos|windows>
# and the same by hand. set -e names the one that failed.
set -eu
os=$1
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
jobs=4
CC=$(R CMD config CC)

# The pipeline needs a C compiler only. Anything that calls one of these, in
# the library's build or in the package's, leaves a mark.
stubs=$root/tools/replay/build/stubs
mkdir -p "$stubs"
for tool in perl bison yacc; do
  printf '#!/bin/sh\necho "%s called" >> "%s/called"\nexit 1\n' "$tool" "$stubs" \
    > "$stubs/$tool"
  chmod +x "$stubs/$tool"
done

echo "== the library, without R"
PATH="$stubs:$PATH" make -C tools/replay -j$jobs CC="$CC" > tools/replay/build/make.log 2>&1 ||
  { tail -n 50 tools/replay/build/make.log; exit 1; }
! grep -n 'warning:' tools/replay/build/make.log || exit 1
bash tools/ci/check-symbols.sh tools/replay/build

echo "== the bridge and the patches"
(cd tools/replay/build && ./selftest)

echo "== PARI's own test suite"
tools/replay/run.sh -j $jobs

if [ "$os" != windows ]; then
  echo "== interrupts by looking for them, as on Windows"
  make -C tools/replay -j$jobs CC="$CC" BUILD=build-poll \
    CFLAGS="-O2 -g -DPARI_POLL_INTERRUPTS" > tools/replay/build/make-poll.log 2>&1 ||
    { tail -n 50 tools/replay/build/make-poll.log; exit 1; }
  (cd tools/replay/build-poll && ./selftest)
fi

if [ "$os" = ubuntu ]; then
  echo "== the package, without Perl"
  mkdir -p tools/replay/build/lib
  PATH="$stubs:$PATH" MAKEFLAGS=-j$jobs \
    R CMD INSTALL --no-docs -l tools/replay/build/lib . > tools/replay/build/install.log 2>&1 ||
    { tail -n 50 tools/replay/build/install.log; exit 1; }
  ./cleanup

  echo "== the same under the address and undefined-behaviour sanitizers"
  # A whole recomputation, several times slower: once per pull request.
  san=tools/replay/build-san
  make -C tools/replay -j$jobs CC="$CC" BUILD=build-san \
    CFLAGS="-O1 -g -fno-omit-frame-pointer" \
    SAN="-fsanitize=address,undefined" > tools/replay/build/make-san.log 2>&1 ||
    { tail -n 50 tools/replay/build/make-san.log; exit 1; }
  (cd $san && ./selftest)
  tools/replay/run.sh -j $jobs -d $san/replay -o $san/out -t 1800
fi

[ ! -e "$stubs/called" ] || { cat "$stubs/called"; exit 1; }
