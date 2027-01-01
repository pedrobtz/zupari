#!/bin/sh
# Import PARI: pinned tarball -> src/vendor/pari, the replay corpus, the
# object lists in src/Makevars.in and src/Makevars.win, and the checksums.
#
#   tools/vendor/import.sh [-t tarball] [-o output-root]
#
# Without -t the tarball is downloaded. Either way its SHA-256 must be the one
# in manifest.tsv. The result depends on nothing but the tarball and the files
# under tools/, so a second run gives the same bytes (tools/vendor/verify).
set -eu
LC_ALL=C; export LC_ALL

root=$(cd "$(dirname "$0")/../.." && pwd)
out=$root
tarball=
while getopts t:o: opt; do
  case $opt in
    t) tarball=$OPTARG ;;
    o) out=$OPTARG ;;
    *) exit 2 ;;
  esac
done

row=$(awk -F'\t' '$1 == "pari"' "$root/tools/vendor/manifest.tsv")
version=$(printf '%s' "$row" | cut -f2)
url=$(printf '%s' "$row" | cut -f3)
sha=$(printf '%s' "$row" | cut -f4)

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"
  else shasum -a 256 "$@"; fi
}

if [ -z "$tarball" ]; then
  tarball=$tmp/pari.tar.gz
  # A release moves to OLD/<major.minor>/ when the next one comes out.
  old=$(printf '%s' "$url" | sed "s,/unix/,/OLD/${version%.*}/,")
  curl -fsSL --retry 3 --max-time 300 -o "$tarball" "$url" ||
    curl -fsSL --retry 3 --max-time 300 -o "$tarball" "$old"
fi
got=$(sha256 "$tarball" | cut -d' ' -f1)
[ "$got" = "$sha" ] || { echo "checksum of $tarball is $got, not $sha" >&2; exit 1; }

tar xzf "$tarball" -C "$tmp"
up=$tmp/pari-$version
new=$tmp/pari

# --- the subset -------------------------------------------------------------
cd "$up"
mkdir -p "$new/generated"
for f in COPYING AUTHORS \
    src/basemath/*.[ch] src/modules/*.c src/headers/*.h \
    src/language/*.[chy] src/kernel/none/*.[ch] \
    src/mt/mt.[ch] src/mt/single.[ch] \
    src/graph/plotport.c src/graph/plottty.c src/graph/rect.h \
    src/systems/mingw/mingw.[ch] src/systems/mingw/pwinver.h; do
  case $f in
    src/language/readline.c) continue ;;  # completion for gp's prompt
  esac
  mkdir -p "$new/$(dirname "$f")"
  cp "$f" "$new/$f"
done

# --- patches ----------------------------------------------------------------
cd "$new"
for p in "$root"/tools/patches/*.patch; do
  [ -e "$p" ] || continue
  patch -s -p1 -F0 < "$p" || { echo "$p does not apply" >&2; exit 1; }
done
if find . -name '*.orig' -o -name '*.rej' | grep .; then exit 1; fi

# --- constants as wide as PARI's long on Windows x64 ------------------------
find src -type f -name '*.[chy]' | sort | while read -r f; do
  sed -f "$root/tools/vendor/llp64.sed" "$f" > "$tmp/conv"
  cat "$tmp/conv" > "$f"
done

# --- generated files --------------------------------------------------------
# What upstream's Makefile builds for the portable kernel, by concatenation
# (config/genkernel and src/kernel/none/MakeLVL1.SH).
k=src/kernel/none
none() { for i in $1; do cat "$k/$i.h"; done; }
{ echo '#ifndef ASMINLINE'; echo '#endif'
  cat $k/asm0.h
  none 'addll mulll bfffo divll divll_pre'; } > generated/parilvl0.h
cat $k/tune.h $k/int.h $k/level1.h > generated/parilvl1.h
cat generated/parilvl0.h generated/parilvl1.h > generated/mpinl.h
cat src/mt/single.h > generated/parimt.h
(cd $k && cat mp.c cmp.c gcdll.c halfgcd.c ratlift.c invmod.c gcd.c gcdext.c \
   mp_indep.c add.c) > generated/mpker.c
set -- $(printf '%s' "$version" | tr . ' ')
sed -e "s/@VERSION@/$version/" \
    -e "s/@VERSION_CODE@/$(($1 * 65536 + $2 * 256 + $3))/" \
    "$root/tools/vendor/paricfg.h" > generated/paricfg.h

# Compiled already as part of a generated file, or needed only to generate one.
(cd $k && rm mp.c cmp.c gcdll.c halfgcd.c ratlift.c invmod.c gcd.c gcdext.c \
   mp_indep.c add.c addll.h asm0.h bfffo.h divll.h divll_pre.h int.h level1.h \
   mulll.h tune.h)
rm src/mt/single.h src/language/parse.y

# --- PROVENANCE -------------------------------------------------------------
{
  cat <<END
PARI $version, GPL-2.0-or-later (COPYING, AUTHORS)
Source: $url
SHA-256: $sha

Written by tools/vendor/import.sh. Do not edit anything in this directory:
change a file in tools/patches/ or tools/vendor/ and run the script again.

src/        a subset of the tarball's src/, with the patches below applied and
            integer constants widened for Windows x64 (tools/vendor/llp64.sed)
generated/  what upstream's Configure and Makefile would generate, for the
            portable C kernel; paricfg.h covers every platform

Patches, in the order applied:
END
  for p in "$root"/tools/patches/*.patch; do
    [ -e "$p" ] || continue
    echo
    echo "$(basename "$p")"
    sed -n '/^--- /q;/^diff /q;p' "$p" | sed -e 's/^/  /' -e 's/ *$//'
  done
} > PROVENANCE

# --- install into the package -----------------------------------------------
mkdir -p "$out/src/vendor" "$out/tools/replay" "$out/tools/vendor"
rm -rf "$out/src/vendor/pari" "$out/tools/replay/corpus"
find . -type d -exec chmod 755 {} +
find . -type f -exec chmod 644 {} +
cp -R "$new" "$out/src/vendor/pari"

mkdir -p "$out/tools/replay/corpus/in" "$out/tools/replay/corpus/32"
cp "$up"/src/test/in/* "$out/tools/replay/corpus/in/"
cp "$up"/src/test/32/* "$out/tools/replay/corpus/32/"
cp "$up"/src/gp/whatnow.[ch] "$up/src/gp/gp.h" "$out/tools/replay/corpus/"
find "$out/tools/replay/corpus" -type f -exec chmod 644 {} +

# The object lists. Portable make has no wildcards.
objects() {
  (cd "$out/src" && find vendor/pari -name '*.c' | grep -v /systems/ |
     sort | sed -e 's/\.c$/.o/' -e 's/^/  /' -e 's/$/ \\/' | sed '$s/ \\$//')
}
for f in Makevars.in Makevars.win; do
  objects > "$tmp/objects"
  sed -e '/^@PARI_OBJECTS@$/{' -e "r $tmp/objects" -e 'd' -e '}' \
    "$root/tools/vendor/$f" > "$out/src/$f"
done

cd "$out"
find src/vendor/pari tools/replay/corpus -type f | sort | tr '\n' '\0' |
  if command -v sha256sum >/dev/null 2>&1; then xargs -0 sha256sum
  else xargs -0 shasum -a 256; fi > tools/vendor/checksums.sha256
echo "PARI $version: $(wc -l < tools/vendor/checksums.sha256 | tr -d ' ') files"
