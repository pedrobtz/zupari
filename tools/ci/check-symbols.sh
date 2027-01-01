#!/bin/sh
# No object of the library may reference what does not belong in R: the
# process's streams and its end, other programs, foreign code, the environment,
# files.
# R CMD check looks for the first two groups only.
#
#   tools/ci/check-symbols.sh <directory of objects>
set -eu
dir=$1
root=$(cd "$(dirname "$0")/../.." && pwd)

forbidden='stdout stderr stdin __stdoutp __stderrp __stdinp __acrt_iob_func __iob_func
printf vprintf puts putchar sprintf vsprintf __sprintf_chk __vsprintf_chk __printf_chk
exit _exit _Exit abort quick_exit __assert_fail __assert_rtn _assert
system _system popen _popen pclose _pclose fork vfork execv execve execvp execl posix_spawn
dlopen dlsym LoadLibraryA LoadLibraryW GetProcAddress
getenv _wgetenv putenv _putenv setenv RegOpenKeyExA
fopen fopen64 _wfopen fdopen freopen open open64 _open _sopen creat opendir readdir unlink _unlink
remove rename mkdir _mkdir rmdir stat stat64 __xstat _stat64 lstat access _access faccessat
mkstemp tmpfile tmpnam tempnam getcwd chdir readlink getpwnam getpwuid
CreateFileA CreateFileW GetFileAttributesA DeleteFileA
alarm setitimer rand srand random srandom rand_r drand48'
forbidden=$(echo $forbidden)

find "$dir" -name '*.o' ! -name replay.o ! -name selftest.o ! -name whatnow.o |
  sort > "$dir/objects.txt"
count=$(wc -l < "$dir/objects.txt" | tr -d ' ')
[ "$count" -gt 150 ] || { echo "only $count objects in $dir"; exit 1; }

# One object at a time, to be able to name it. Mach-O puts one underscore
# before every name, and an import on Windows is __imp_<name>.
case $(uname -s) in Darwin) lead=_ ;; *) lead= ;; esac
xargs nm -A -u < "$dir/objects.txt" 2>/dev/null |
  awk -v lead="$lead" -v list="$forbidden" '
    BEGIN { n = split(list, a, /[ \n]+/); for (i = 1; i <= n; i++) bad[a[i]] = 1 }
    { s = $NF; seen++
      if (lead != "" && index(s, lead) == 1) s = substr(s, length(lead) + 1)
      sub(/^__imp_/, "", s)
      sub(/\$.*$/, "", s)  # a variant of macOS, such as _stat$INODE64
      if (s in bad) { print "FAIL " $0; failed = 1 } }
    END { if (seen < 1000) { print "FAIL nm listed only " seen " symbols"; failed = 1 }
          exit failed }'

if grep -rn --include='*.[ch]' '__DATE__\|__TIME__' "$root/src"; then
  echo "FAIL the build would differ from one day to the next"; exit 1
fi
echo "ok: $count objects reference nothing that belongs to the host"
