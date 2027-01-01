#!/bin/sh
# Build PARI and the bridge, instrumented, for the fuzz target to link. fuzz.yml
# runs this with FUZZ_CC, FUZZ_CFLAGS and FUZZ_OUT.
set -eu
# PARI calls its functions through pointers of another type (tools/ci/ubsan.supp).
make -C tools/replay -j"$(nproc 2>/dev/null || echo 4)" BUILD="$FUZZ_OUT" \
  CC="$FUZZ_CC" CFLAGS="$FUZZ_CFLAGS -fno-sanitize=function" \
  "$FUZZ_OUT/libzupari.a" > "$FUZZ_OUT/make.log" 2>&1 ||
  { tail -n 40 "$FUZZ_OUT/make.log"; exit 1; }
