#!/usr/bin/env bash
# One R CMD check compiles PARI twice: to build the vignette, then to check. With
# ccache the second takes what the first compiled. Run by the `pre-install` input
# of R-CMD-check.yaml, and only on GitHub's Ubuntu runners: macOS, Windows and the
# containers do not set ImageOS to this, and nothing happens there.
#
# ccache goes in front of the compiler on the PATH, under the compiler's name. So
# CC and its flags are R's own, in the log and in what the check reports.
set -eu

case "${ImageOS:-}" in
  ubuntu*) ;;
  *) echo "ccache: not for this job"; exit 0 ;;
esac

if ! { sudo apt-get install -y -q ccache ||
       { sudo apt-get update -q && sudo apt-get install -y -q ccache; }; }; then
  echo "ccache: not installed, so PARI is compiled twice"
  exit 0
fi

echo /usr/lib/ccache >> "$GITHUB_PATH"
{
  echo "CCACHE_DIR=$RUNNER_TEMP/ccache"
  # The two builds are in two directories. Only debug information has the name.
  echo "CCACHE_NOHASHDIR=true"
  echo "CCACHE_MAXSIZE=1G"
} >> "$GITHUB_ENV"
ls -l /usr/lib/ccache/gcc
