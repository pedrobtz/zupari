/* What the bridge and the patches promise, checked without R.
 *
 * Runs in the current directory, where it writes selftest.stdout. Reports on
 * stderr and ends with the number of failures. */
#include "../../src/bridge.h"

#include <signal.h>

#include "pari.h"
#include "paripriv.h"

/* malloc() fails for an absurd size, as it does without AddressSanitizer. */
const char *__asan_default_options(void);
const char *
__asan_default_options(void) { return "allocator_may_return_null=1"; }

static int failures = 0;

static void
check(int ok, const char *what)
{
  if (!ok) failures++;
  fprintf(stderr, "%s %s\n", ok ? "ok  " : "FAIL", what);
}

static int
gives(const char *code, const char *want)
{
  const char *text;
  zp_status status = zp_eval(code, &text);
  if (status == ZP_OK && !strcmp(text, want)) return 1;
  fprintf(stderr, "  %s: status %d, \"%s\", %s %s\n", code, (int)status, text,
          zp_error_name(), zp_error_message());
  return 0;
}

static int
raises(const char *code, const char *name)
{
  const char *text;
  zp_status status = zp_eval(code, &text);
  if (status == ZP_ERROR && !strcmp(zp_error_name(), name)) return 1;
  fprintf(stderr, "  %s: status %d, \"%s\", %s %s\n", code, (int)status, text,
          zp_error_name(), zp_error_message());
  return 0;
}

static int
exists(const char *path)
{
  FILE *f = fopen(path, "r");
  if (f) fclose(f);
  return f != NULL;
}

static zp_status nested_status;
static void
nested(void *data)
{
  const char *text;
  (void)data;
  nested_status = zp_eval("1", &text);
}

static void *huge; /* not local: a compiler drops a malloc() no one reads */
static void
huge_realloc(void *data)
{
  (void)data;
  pari_realloc_ip(&huge, ~(size_t)0 / 4);
}

static void
buffers(void *data) { *(long *)data = (long)pari_buffers_count(); }

static void
stack_top(void *data) { *(int *)data = avma == pari_mainstack->top; }

static void
temporary_name(void *data)
{
  char *s = pari_unique_filename("zupari");
  *(int *)data = *s != 0;
  remove(s);
  pari_free(s);
}

#ifndef _WIN32
static void host_handler(int sig) { (void)sig; }
static int
host_still_handles(int sig)
{
  struct sigaction now;
  sigaction(sig, NULL, &now);
  return now.sa_handler == host_handler;
}
#endif

int
main(void)
{
  const char *text;
  int i, yes = 0, good = 1;
  long left = 1;
  long size;
  FILE *f;

  if (!freopen("selftest.stdout", "w", stdout)) return 99;

  check(zp_eval("1", &text) == ZP_NOT_STARTED, "not started");
  zp_stop();
  check(1, "stop before start");

#ifndef _WIN32
  signal(SIGINT, host_handler); signal(SIGSEGV, host_handler);
  signal(SIGFPE, host_handler); signal(SIGPIPE, host_handler);
#endif
  check(zp_start(8000000, 0) == ZP_OK, "start");
  check(zp_start(8000000, 0) == ZP_OK, "start again");
  check(zp_version(&text) == ZP_OK && !strncmp(text, "2.", 2), "version");

  check(gives("2^127-1", "170141183460469231731687303715884105727"), "eval");
  check(gives("x^2+1;", "x^2 + 1"), "eval, value of a statement");
  check(gives("for(i=1,3,)", ""), "eval, no value");
  check(gives("factor(2^64+1)", "[274177, 1; 67280421310721, 1]"), "eval, matrix");

  /* errors leave by the bridge, and the next call works */
  check(raises("1/0", "e_INV") && strstr(zp_error_message(), "impossible inverse"),
        "error name and message");
  check(raises("1+", "e_SYNTAX"), "syntax error");
  check(raises("error(\"mine\")", "e_USER"), "user error");
  for (i = 0; i < 2000 && good; i++) good = raises("[1,2]^-1/0", "e_TYPE");
  check(good && gives("1+1", "2"), "2000 errors in a row");
  check(zp_run(stack_top, &yes) == ZP_OK && yes, "stack given back");
  check(zp_run(buffers, &left) == ZP_OK && left == 0, "errors leave no buffer behind");
  check(raises("vector(10^7,i,i)", "e_STACK") && gives("1+1", "2"), "stack overflow");
  zp_eval("f(n)=1+f(n+1)", &text);
  check(raises("f(1)", "e_MISC") && gives("1+1", "2"),
        "endless recursion");
  check(zp_eval("allocatemem(20000000)", &text) == ZP_RESIZED && gives("1+1", "2"),
        "stack resized");
  check(zp_run(nested, NULL) == ZP_OK && nested_status == ZP_BUSY, "nested call refused");
  check(zp_run(huge_realloc, NULL) == ZP_ERROR && PARI_SIGINT_block == 0,
        "a failed realloc leaves interrupts unblocked");

  /* blocked: no program, no foreign code, nothing of the host's environment */
  check(raises("system(\"echo > marker\")", "e_ARCH"), "blocked: system");
  check(raises("extern(\"echo > marker\")", "e_ARCH"), "blocked: extern");
  check(raises("externstr(\"echo > marker\")", "e_ARCH"), "blocked: externstr");
  check(raises("fileextern(\"echo > marker\")", "e_ARCH"), "blocked: fileextern");
  check(raises("fileextern(\"cat > marker\",\"w\")", "e_ARCH"),
        "blocked: fileextern for writing");
  check(!exists("marker"), "blocked: no program ran");
  check(raises("install(\"addii\",\"GG\")", "e_ARCH"), "blocked: install");
  check(raises("getenv(\"PATH\")", "e_ARCH"), "blocked: getenv");
  check(raises("alarm(1)", "e_ARCH"), "blocked: alarm");
  check(raises("alarm(1,1)", "e_ARCH"), "blocked: alarm around code");

  check(raises("input()", "e_MISC"), "input: no terminal to wait for");
  check(zp_run(temporary_name, &yes) == ZP_OK && yes, "name of a temporary file");

  /* streams: PARI prints, and nothing reaches the process's stdout */
  check(gives("print(\"leak\");printf(\"%d\",1);warning(\"leak\");1", "1"),
        "streams: printing");
  fflush(stdout);
  f = fopen("selftest.stdout", "r");
  fseek(f, 0, SEEK_END); size = ftell(f); fclose(f);
  check(size == 0, "streams: stdout untouched");

  for (i = 0, good = 1; i < 3; i++)
  {
    zp_stop();
    good = good && zp_eval("1", &text) == ZP_NOT_STARTED
      && zp_start(4000000, 64000000) == ZP_OK && gives("bnfinit(x^2+23).no", "3");
  }
  check(good, "stop and start again");
  check(gives("#vector(10^6,i,i)", "1000000"), "stack grows up to its limit");
  check(raises("vector(10^7,i,i)", "e_STACK") && gives("1+1", "2"), "limit of growth");
#ifndef _WIN32
  zp_stop();
  check(host_still_handles(SIGINT) && host_still_handles(SIGSEGV)
        && host_still_handles(SIGFPE) && host_still_handles(SIGPIPE),
        "the host's signal handlers");
#endif
  fclose(stdout); remove("selftest.stdout");
  fprintf(stderr, "%d failures\n", failures);
  return failures;
}
