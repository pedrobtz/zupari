#!/usr/bin/env bash
# One R CMD check compiles PARI twice: to build the vignette, then to check. With
# ccache the second takes what the first compiled. Run by the `pre-install` input
# of R-CMD-check.yaml, and only on GitHub's Ubuntu runners: macOS, Windows and the
# containers do not set ImageOS to this, and nothing happens there.
#
# The user Makevars puts ccache in front of R's own compiler and changes no flag.
# The check asks the compiler for its version through ccache and gets the same.
set -eu

case "${ImageOS:-}" in
  ubuntu*) ;;
  *) echo "ccache: not for this job"; exit 0 ;;
esac

if ! sudo apt-get install -y -q ccache; then
  echo "ccache: not installed, so PARI is compiled twice"
  exit 0
fi

# The two builds are in two directories. Only debug information has the name.
export CCACHE_DIR="$RUNNER_TEMP/ccache" CCACHE_NOHASHDIR=true
printf '%s\n' "CCACHE_DIR=$CCACHE_DIR" "CCACHE_NOHASHDIR=true" >> "$GITHUB_ENV"

cc=$(R CMD config CC)
mkdir -p ~/.R
echo "CC = ccache $cc" >> ~/.R/Makevars

# One file compiled by R in two directories: the log must show one hit.
for dir in "$RUNNER_TEMP/one" "$RUNNER_TEMP/two"; do
  mkdir -p "$dir"
  echo 'int zupari_ccache(void) { return 1; }' > "$dir/try.c"
  (cd "$dir" && R CMD SHLIB try.c)
done
ccache --show-stats --verbose
