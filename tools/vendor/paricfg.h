/* PARI's configuration inside zupari. Upstream's Configure writes one such
 * file per machine; this one covers every supported platform, because the C
 * preprocessor knows all that differs between them.
 *
 * Left undefined on purpose, so that PARI compiles its "not available on this
 * system" branch and the feature raises a PARI error:
 *   HAS_SYSTEM, HAS_DLOPEN   system(), install(): no shell, no foreign code
 *   HAS_ALARM                alarm(): SIGALRM belongs to R
 *   HAS_GETENV               the environment belongs to R
 *   HAS_STAT                 no file name is looked up
 *   HAS_WAITPID, HAS_SETSID  pari_daemon() forks
 *   HAS_ISATTY, HAS_TIOCGWINSZ  PARI never sees a terminal
 *   HAS_SSE2, HAS_AVX, HAS_NEON  portable C only
 *   ZCAT, READLINE, GP_MIME_OPEN  programs of the host
 * PARI_NO_PIPES, PARI_NO_INSTALL and PARI_NO_FILES do the same where upstream has no switch
 * (tools/patches/). */
#ifndef __PARICFG_H__
#define __PARICFG_H__

#define PARIVERSION "GP/PARI CALCULATOR Version @VERSION@ (released)"
#define PARIINFO "zupari (portable C kernel)"
#define PARI_VERSION_CODE @VERSION_CODE@
#define PARI_VERSION(a,b,c) (((a) << 16) + ((b) << 8) + (c))
#define PARI_VERSION_SHIFT 8
#define PARI_VCSVERSION ""
#define PARI_MT_ENGINE "single"
#define PARI_COMPILE_DATE "(not recorded)"

#define GPHELP ""
#define GPDATADIR ""
#define SHELL_Q '\''

#define ASMINLINE

/* 64-bit `long` everywhere except Windows x64, where parigen.h redefines
 * `long` as `long long`. */
#if defined(_WIN64) || defined(__LP64__) || defined(_LP64)
#  define LONG_IS_64BIT
#  define PARI_DOUBLE_FORMAT -
#elif defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
#  define PARI_DOUBLE_FORMAT 0 /* 32-bit: never built by zupari's CI */
#else
#  define PARI_DOUBLE_FORMAT 1
#endif

#define HAS_EXP2
#define HAS_LOG2
#define HAS_RINT
#define HAS_STRFTIME
#define HAS_VSNPRINTF
#define STACK_CHECK
#define PARI_NO_PIPES
#define PARI_NO_INSTALL
#define PARI_NO_FILES

#ifndef _WIN32
#  define UNIX
#  define HAS_MMAP
#  define HAS_SIGACTION
#  define HAS_SIGSETJMP
#  define USE_GETRUSAGE 1
#  define USE_GETTIMEOFDAY 1
#endif

#endif
