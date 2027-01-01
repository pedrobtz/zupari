#!/bin/sh
# Replay PARI's test suite and compare with upstream's expected output.
#
#   tools/replay/run.sh [-d driver] [-j jobs] [-t seconds] [-o dir] [file...]
#
# One process per file. Exit status 1 when a file differs, crashes, writes a
# sanitizer report or takes too long; the differences are in <dir>/*.diff.
# tools/replay/exceptions.tsv lists the files that are not run, and those whose
# expected output is changed first, each with the reason.
#
# Normalised on both sides before comparing, and nothing else:
#   - carriage returns, which Windows adds
#   - the line "Total time spent: <ms>", which is a time
set -eu
here=$(cd "$(dirname "$0")" && pwd)
driver=$here/build/replay jobs=4 limit=300 out=$here/build/out

if [ "${1-}" = --one ]; then  # --one driver limit out name
  driver=$2 limit=$3 out=$4 name=$5
  {
    # src/test/dotest wraps every file in these two lines
    echo 'gettime();0;'
    cat "$here/corpus/in/$name"
    echo 'print("Total time spent: ",gettime);'
  } > "$out/$name.in"
  status=0
  (cd "$out/work" && "$driver" "$limit" "$out/$name.in") \
    > "$out/$name.raw" 2> "$out/$name.err" || status=$?
  norm() { tr -d '\r' < "$1" | sed -e '/^Total time spent: [0-9]*$/d'; }
  norm "$out/$name.raw" > "$out/$name.got"
  expected=$here/corpus/32/$name  # upstream has none for an empty output
  [ -f "$expected" ] || expected=/dev/null
  norm "$expected" > "$out/$name.want"
  verdict=ok
  if [ -f "$here/deviations/$name.diff" ]; then
    tr -d '\r' < "$here/deviations/$name.diff" > "$out/$name.dev"
    patch -s "$out/$name.want" "$out/$name.dev" > /dev/null 2>&1 ||
      verdict=STALE-DEVIATION
  fi
  ms=$(tr -d '\r' < "$out/$name.raw" | sed -n 's/^Total time spent: //p' | tail -n 1)
  diff "$out/$name.want" "$out/$name.got" > "$out/$name.diff" 2>&1 || verdict=DIFF
  [ ! -s "$out/$name.err" ] || verdict=STDERR
  [ "$status" = 0 ] || verdict="EXIT:$status"
  [ "$status" != 124 ] || verdict=TIMEOUT
  printf '%s\t%s\t%s\n' "$name" "$verdict" "${ms:-}" > "$out/$name.result"
  exit 0
fi

while getopts d:j:t:o: opt; do
  case $opt in
    d) driver=$OPTARG ;; j) jobs=$OPTARG ;;
    t) limit=$OPTARG ;; o) out=$OPTARG ;; *) exit 2 ;;
  esac
done
shift $((OPTIND - 1))
case $driver in /*|?:*) ;; *) driver=$(pwd)/$driver ;; esac
[ -x "$driver" ] || [ -x "$driver.exe" ] || { echo "no driver: $driver" >&2; exit 2; }
rm -rf "$out"; mkdir -p "$out/work"
out=$(cd "$out" && pwd)

if [ $# -gt 0 ]; then
  printf '%s\n' "$@" > "$out/files"
else
  # An exception that names no file, or gives no reason, is a mistake, and so
  # is a deviation that is not listed.
  tab=$(printf '\t')
  tr -d '\r' < "$here/exceptions.tsv" | grep -v '^#' > "$out/exceptions"
  while IFS=$tab read -r f what why; do
    case $what in
      skip) ok=1 ;;
      deviates) [ -f "$here/deviations/$f.diff" ] && ok=1 || ok= ;;
      *) ok= ;;
    esac
    [ -n "$ok" ] && [ -n "$why" ] && [ -f "$here/corpus/in/$f" ] ||
      { echo "bad line in exceptions.tsv: $f" >&2; exit 2; }
  done < "$out/exceptions"
  for d in "$here"/deviations/*.diff; do
    f=$(basename "$d" .diff)
    grep -q "^$f${tab}deviates${tab}" "$out/exceptions" ||
      { echo "unlisted deviation: $f" >&2; exit 2; }
  done
  awk -F'\t' '$2 == "skip" {print $1}' "$out/exceptions" | sort > "$out/skipped"
  (cd "$here/corpus/in" && ls) | sort | comm -23 - "$out/skipped" > "$out/files"
fi

xargs -n 1 -P "$jobs" sh "$here/run.sh" --one "$driver" "$limit" "$out" \
  < "$out/files"

total=$(wc -l < "$out/files" | tr -d ' ')
cat "$out"/*.result > "$out/results.tsv"
ran=$(wc -l < "$out/results.tsv" | tr -d ' ')
bad=$(awk -F'\t' '$2 != "ok"' "$out/results.tsv")
echo "replayed $ran of $total files"
[ ! -f "$out/skipped" ] || echo "skipped: $(tr '\n' ' ' < "$out/skipped")"
echo "slowest (ms):"
sort -t "$(printf '\t')" -k3,3nr "$out/results.tsv" | head -n 5 | sed 's/^/  /'
[ "$ran" = "$total" ] || { echo "FAIL: $((total - ran)) files gave no result"; exit 1; }
[ -n "$bad" ] || { echo "ok: every file gives the expected output"; exit 0; }
echo "FAIL:"
printf '%s\n' "$bad"
printf '%s\n' "$bad" | cut -f1 | head -n 20 | while read -r f; do
  echo "--- $f"
  head -n 20 "$out/$f.diff"
  head -n 20 "$out/$f.err"
done
exit 1
