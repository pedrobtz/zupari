/* What the bridge and the patches promise, checked without R.
 *
 * Runs in the current directory, where it writes selftest.stdout. Reports on
 * stderr and ends with the number of failures. */
#include "../../src/bridge.h"

#include <float.h>
#include <signal.h>

#ifdef _WIN32
#  include <windows.h>
#  include <psapi.h>
#else
#  include <pthread.h>
#  include <sys/mman.h>
#  include <unistd.h>
#endif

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

/* The value of code as text. */
static zp_status
evaluate(const char *code, const char **text)
{
  void *value;
  zp_status status = zp_eval(code, &value);
  *text = "";
  if (value)
  {
    status = zp_text(value, text);
    zp_free(value);
  }
  return status;
}

static int
gives(const char *code, const char *want)
{
  const char *text;
  zp_status status = evaluate(code, &text);
  if (status == ZP_OK && !strcmp(text, want)) return 1;
  fprintf(stderr, "  %s: status %d, \"%s\", %s %s\n", code, (int)status, text,
          zp_error_name(), zp_error_message());
  return 0;
}

static int
raises(const char *code, const char *name)
{
  const char *text;
  zp_status status = evaluate(code, &text);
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

/* x op y, for whole doubles, as text. */
static int
operates(const char *op, double x, double y, const char *want)
{
  zp_arg a[2];
  void *value;
  const char *text = "";
  int i, answer, good;
  double v[2];
  v[0] = x; v[1] = y;
  for (i = 0; i < 2; i++)
  {
    a[i].kind = ZP_DOUBLES; a[i].digits = 0;
    a[i].shape.form = ZP_SCALAR;
    a[i].shape.n = a[i].shape.rows = a[i].shape.cols = 1;
    a[i].of.doubles = v + i;
  }
  if (zp_operate(op, a, 2, &value, &answer) != ZP_OK) return 0;
  if (!value) return !strcmp(want, answer ? "true" : "false");
  good = zp_text(value, &text) == ZP_OK && !strcmp(text, want);
  zp_free(value);
  return good;
}

/* Every entry of code as a double, or how it failed and where. */
static zp_status
numbers(const char *code, double *out, size_t *at)
{
  void *value;
  zp_status status = zp_eval(code, &value);
  if (status == ZP_OK) status = zp_numbers(value, out, NULL, at);
  zp_free(value);
  return status;
}

static zp_status nested_status;
static void
nested(void *data)
{
  const char *text;
  (void)data;
  nested_status = evaluate("1", &text);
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

static int
contains(const char *s, const char *part) { return strstr(s, part) != NULL; }

/* Free handles in an order of their own, and look at the others. */
static int
handles(void)
{
  enum { N = 60 };
  void *h[N];
  char want[64];
  const char *text;
  int i, k, good = 1;
  for (i = 0; i < N; i++)
  {
    snprintf(want, sizeof(want), "[%d,x^%d+1/3,[\"%d\"]]", i, i+1, i);
    if (zp_eval(want, &h[i]) != ZP_OK || !h[i]) return 0;
  }
  for (k = 0; k < N; k++)
  {
    i = 37*k % N; /* 37 and N have no common factor */
    snprintf(want, sizeof(want), "[%d, x%s%.0d + 1/3, [\"%d\"]]", i,
             i? "^": "", i? i+1: 0, i);
    good = good && zp_text(h[i], &text) == ZP_OK && !strcmp(text, want);
    if (!good) fprintf(stderr, "  %s, not %s\n", text, want);
    zp_free(h[i]);
    good = good && gives("vector(1000,i,i^2)[1000]", "1000000");
  }
  return good;
}

static size_t
in_use(void)
{ /* memory this process has asked for */
#ifdef _WIN32
  PROCESS_MEMORY_COUNTERS m;
  if (GetProcessMemoryInfo(GetCurrentProcess(), &m, sizeof(m)))
    return m.PagefileUsage;
#endif
  return 0;
}

#ifndef _WIN32
/* to return from a real fault would repeat it for ever */
static void
host_handler(int sig)
{
  static const char text[] = "FAIL a memory fault\n";
  if (sig != SIGSEGV && sig != SIGFPE) return;
  _exit(write(2, text, sizeof(text) - 1) < 0 ? 2 : 1);
}
static int
host_still_handles(int sig)
{
  struct sigaction now;
  sigaction(sig, NULL, &now);
  return now.sa_handler == host_handler;
}
#endif

/*************************** interrupts ******************************/
static double
now(void)
{
#ifdef _WIN32
  return (double)GetTickCount64() / 1000;
#else
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec;
#endif
}

static double stop_at; /* when the user wants to stop */

#ifdef PARI_POLL_INTERRUPTS
static int asked, busy;
static void *to_free;
static int
wants_to_stop(void)
{
  void *none;
  asked++;
  /* what a host can do in here: collect garbage, and try to come back in */
  zp_free(to_free); to_free = NULL;
  if (zp_eval("2", &none) != ZP_BUSY || zp_stop()) busy = 0;
  return now() >= stop_at;
}
static int interrupt_after(double wait) { stop_at = now() + wait; return 1; }
static void interrupt_done(void) { stop_at = HUGE_VAL; }
#else
static pthread_t main_thread, sender;
static volatile sig_atomic_t stopped;
static int to_itself; /* the signal comes to another thread than PARI's */
static void *
send(void *wait)
{
  double left = *(double *)wait - now();
  if (left > 0) usleep((useconds_t)(1e6 * left));
  /* again and again: the host gets one that comes before PARI has begun */
  do pthread_kill(to_itself ? pthread_self() : main_thread, SIGINT);
  while (!stopped && !usleep(1000) && !stopped);
  return NULL;
}
static int
interrupt_after(double wait)
{
  main_thread = pthread_self(); stopped = 0;
  stop_at = now() + wait;
  return !pthread_create(&sender, NULL, send, &stop_at);
}
static void interrupt_done(void) { stopped = 1; pthread_join(sender, NULL); }
#endif

/* Without an interrupt some of these loops run for hours. */
#ifndef _WIN32
static const char *running = "";
static void
give_up(int sig)
{
  static const char text[] = "  not interrupted for a minute: ";
  (void)sig;
  if (write(2, text, sizeof(text) - 1) < 0 || write(2, running, strlen(running)) < 0
      || write(2, "\nFAIL\n", 6) < 0) _exit(2);
  _exit(1);
}
static void
limit(const char *code)
{ running = code; signal(SIGALRM, give_up); alarm(*code ? 60 : 0); }
#else
static void limit(const char *code) { (void)code; }
#endif

/* A busy machine can hold up one try. A loop that does not look for an interrupt
 * holds up every one: each of these runs for 10 seconds at least. */
/* One long loop of the library, on operands made before, so that an interrupt
 * comes in the loop and not while GP makes them. The matrices are random and
 * square, so of a large rank. */
static GEN operand; /* a clone */
static void
make_operand(void *data)
{
  const char *kind = (const char *)data;
  const long n = *kind == 'c' ? 3000 : 12000;
  long i, j;
  GEN x;
  if (*kind == '/') x = mkvec2(int2n(64000000), subiu(int2n(32000000), 1));
  else if (*kind == 'r')
    x = mkvec2(divru(real_1(30000000), 3), divru(real_1(30000000), 7));
  else if (*kind == '2')
  {
    x = zero_F2m_copy(4 * n / 3, 4 * n / 3);
    for (i = 1; i < lg(x); i++)
      for (j = 2; j < lg(gel(x,i)) - 1; j++) uel(gel(x,i), j) = pari_rand();
  }
  else if (*kind == '3')
  {
    x = zero_F3m_copy(n, n);
    for (i = 1; i <= n; i++)
      for (j = 1; j <= n; j++) F3m_set(x, j, i, random_Fl(3));
  }
  else
  {
    x = cgetg(n + 1, t_MAT);
    for (i = 1; i <= n; i++)
    {
      gel(x,i) = cgetg(n + 1, t_VECSMALL);
      for (j = 1; j <= n; j++) uel(gel(x,i), j) = random_Fl(1000003);
    }
  }
  operand = gclone(x);
}
static void
run_loop(void *data)
{
  const char *kind = (const char *)data;
  GEN x = operand;
  if (*kind == '/') (void)dvmdii(gel(x,1), gel(x,2), NULL);
  else if (*kind == 'r') (void)divrr(gel(x,1), gel(x,2));
  else if (*kind == '2') (void)F2m_ker(x);
  else if (*kind == '3') (void)F3m_ker(x);
  else (void)Flm_charpoly(x, 1000003);
}
static void free_operand(void *data) { (void)data; gunclone(operand); }

/* GP code, or with an operand the name of a loop. */
static zp_status
start_long(const char *code)
{
  const char *text;
  if (operand) return zp_run(run_loop, (void *)code);
  return evaluate(code, &text);
}

static int
stops(const char *code)
{
  int try;
  double late = 0;
  for (try = 0; try < 3; try++)
  {
    zp_status status;
    if (!interrupt_after(0.2)) return 0;
    limit(code);
    status = start_long(code);
    limit("");
    late = now() - stop_at;
    interrupt_done();
    if (status != ZP_INTERRUPTED)
    {
      fprintf(stderr, "  %s: status %d, %s\n", code, (int)status, zp_error_message());
      return 0;
    }
    if (!gives("factor(2^64+1)", "[274177, 1; 67280421310721, 1]")) return 0;
    if (late < 1) return 1;
    if (late > 5) break;
  }
  fprintf(stderr, "  %s: stopped after %.2f s\n", code, late);
  return 0;
}

static void
caught_in_block(void *data)
{
  (void)data;
  pari_CATCH(CATCH_ALL) { *(int *)data = PARI_SIGINT_block == 0; }
  pari_TRY { (void)newblock(~(size_t)0 / 64); }
  pari_ENDCATCH
}

/* A handle that is freed while PARI runs keeps its value until the end. */
static void
free_inside(void *data)
{
  GEN z = (GEN)zp_pari_value(data);
  zp_free(data);
  if (!gequal(z, gp_read_str("[2^100,x]"))) pari_err(e_MISC, "gone");
}

#ifndef PARI_POLL_INTERRUPTS
/* Interrupt at any moment, and compute again. */
static int
any_moment(void)
{
  static const struct { const char *code, *value; } work[] = {
    { "bnfinit(x^3-x^2+30*x+7).cyc", NULL }, { "factor(2^137-1)", NULL },
    { "#Str(3^200000/7^50000)", NULL }, { "ellanalyticrank(ellinit([0,0,1,-7,6]))[1]", "3" },
    { "vecsum(vector(20000,i,i^2))", "2666866670000" },
    { "s=0;forprime(p=2,10^5,s+=p);s", "454396537" },
    { "iferr(factor(10^40+1);1/0,E,errname(E))", "\"e_INV\"" }
  };
  enum { N = sizeof(work) / sizeof(*work) };
  char *want[N];
  const char *text;
  int i, good = 1, hits = 0;
  for (i = 0; i < N; i++)
  {
    good = good && evaluate(work[i].code, &text) == ZP_OK;
    want[i] = (char *)malloc(strlen(text) + 1); strcpy(want[i], text);
    if (work[i].value) good = good && !strcmp(text, work[i].value);
  }
  for (i = 0; i < 400 && good; i++)
  {
    int k = i % N;
    zp_status status;
    if (!interrupt_after(1e-6 * (double)(i * 7919 % 20011))) return 0;
    status = evaluate(work[k].code, &text);
    good = status == ZP_INTERRUPTED || (status == ZP_OK && !strcmp(text, want[k]));
    hits += status == ZP_INTERRUPTED;
    interrupt_done();
    good = good && gives(work[k].code, want[k]);
  }
  for (i = 0; i < N; i++) free(want[i]);
  return good && hits > 50;
}

/* LeakSanitizer finds what an interrupt loses, when the program ends. */
static int
no_table_behind(void)
{
  const char *text;
  int i, good = gives("b=bnrinit(bnfinit(x^2-168),[6,[1,1]]);#bnrL1(b,,5)", "15"), hits = 0;
  for (i = 0; i < 40 && good; i++)
  {
    zp_status status;
    if (!interrupt_after(1e-3 * pow(1.2, i))) return 0; /* up to a second */
    status = evaluate(i % 2? "#bnrL1(b,,5)": "#subgrouplist([2^70,2^70,2^70])", &text);
    good = status == ZP_INTERRUPTED || status == ZP_OK;
    hits += status == ZP_INTERRUPTED;
    interrupt_done();
  }
  return gives("kill(b)", "") && good && hits > 5;
}

/* getheap() counts PARI's blocks. w takes a few milliseconds to copy. */
static int
no_copy_behind(void)
{
  static const char *work[] = {
    "while(1,v=w)", "while(1,my(a=w);a[1]=0)", "while(1,M[1,]=w)",
    "while(1,v=List();for(i=1,9,listput(v,w));listinsert(v,w,1))"
  };
  const char *text;
  char before[40];
  int i, k, good = 1;
  evaluate("w=vector(1000,i,2^(64*1000+i));M=matrix(2,1000);v=0", &text);
  for (k = 0; k < (int)(sizeof(work)/sizeof(*work)) && good; k++)
  {
    for (i = 0; i < 41 && good; i++)
    {
      good = interrupt_after(1e-3 * (5 + i % 17))
             && evaluate(work[k], &text) == ZP_INTERRUPTED;
      interrupt_done();
      good = good && evaluate("v=0;M[1,]=vector(1000);getheap()[1]", &text) == ZP_OK;
      if (!good) break;
      if (i == 0) snprintf(before, sizeof(before), "%s", text);
      else if (strcmp(before, text))
      {
        fprintf(stderr, "  %s: %s blocks, then %s\n", work[k], before, text);
        good = 0;
      }
    }
  }
  evaluate("w=M=0", &text);
  return good;
}

/* Statements that change variables, a list and a map all the time. Whatever they were
 * doing, all are as before, or as one of them leaves it. */
static int
whole_after(void)
{
  static const struct { const char *code, *whole; } work[] = {
    { "while(1,sf())", "sx==5&&sy==[1,2]" },
    { "while(1,sg(1))", "sg(2)==[2,2^80]" },
    { "while(1,listsort(L,1))", "listsort(L,1);Vec(L)==vector(60,i,i)" },
    { "while(1,for(i=1,40,mapput(m,i,i));for(i=1,40,if(i%3,mapdelete(m,i))))",
      "k=Vec(m);#k>=13&&k==Set(k)&&#select(i->mapget(m,i)!=i,k)==0" }
  };
  const char *text;
  char before[40];
  int i, k, good = 1;
  evaluate("sf()=local(sx,sy);sx=[sy,3];sy=sx;sx\n"
           "sg(a)=my(b=2^80,c);c=[a,b];return(c)\n"
           "sx=5;sy=[1,2];L=List(vector(60,i,7*i%61));m=Map();for(i=1,40,mapput(m,i,i))",
           &text);
  for (k = 0; k < (int)(sizeof(work)/sizeof(*work)) && good; k++)
    for (i = 0; i < 500 && good; i++)
    {
      good = interrupt_after(1e-6 * (double)(300 + i * 7919 % 997))
             && evaluate(work[k].code, &text) == ZP_INTERRUPTED;
      interrupt_done();
      good = good && gives(work[k].whole, "1");
      if (k > 1 || !good) continue;
      good = evaluate("getheap()[1]", &text) == ZP_OK;
      if (i == 0) snprintf(before, sizeof(before), "%s", text);
      else if (strcmp(before, text))
      {
        fprintf(stderr, "  %s: %s blocks, then %s\n", work[k].code, before, text);
        good = 0;
      }
    }
  if (!good) fprintf(stderr, "  %s, interrupt %d\n", work[k-1].code, i);
  evaluate("kill(sx);kill(sy);kill(sf);kill(sg);kill(L);kill(m);kill(k)", &text);
  return good;
}
#endif

/* name(12, 18), or as many of the two as n says */
static int
calls(const char *name, int n, zp_status status, const char *want)
{
  static const int numbers[] = { 12, 18 };
  const char *text;
  void *value;
  zp_arg a[2];
  int i, good;
  memset(a, 0, sizeof(a));
  for (i = 0; i < 2; i++)
  {
    a[i].kind = ZP_INTEGERS;
    a[i].shape.n = a[i].shape.rows = a[i].shape.cols = 1;
    a[i].of.integers = numbers + i;
  }
  if (zp_call(name, a, n, &value) != status) return 0;
  if (status != ZP_OK) return !value && *zp_error_message();
  good = zp_text(value, &text) == ZP_OK && !strcmp(text, want);
  zp_free(value);
  return good;
}

int
main(void)
{
  static const char *files[] = {
    "read(\"selftest.secret\")", "read(\"./selftest.secret\")", "read()",
    "readvec(\"selftest.secret\")", "readstr(\"selftest.secret\")",
    "\\r selftest.secret", "fileopen(\"selftest.secret\")",
    "fileopen(\"selftest.secret\",\"r\")",
    "fileopen(\"marker\",\"w\")", "fileopen(\"selftest.secret\",\"a\")",
    "write(\"marker\",1)", "write1(\"selftest.secret\",1)",
    "writetex(\"marker\",1)", "writebin(\"marker\",1)",
    "writebin(\"selftest.secret\")", "\\l marker", "default(log,1)",
    "default(log,3)", "psplothraw([1,2],[1,2])", "psploth(x=0,1,x)",
    "iferr(read(\"selftest.secret\"),E,error(E))"
  };
  static const char *kinds[] = {
    "/, integers", "real division", "2: kernel", "3: kernel",
    "characteristic polynomial" };
  static const char *loops[] = {
    "factor(nextprime(10^45)*nextprime(3*10^45))",
    "while(1,iferr(factor(nextprime(10^45)*nextprime(3*10^45)),E,0))",
    "iferr(for(i=1,10^10,),E,0)",
    "for(i=1,10^10,)", "while(1,)", "forprime(p=2,10^11,)",
    "10^(10^7)\\3^(10^6)", "primepi(10^14)",
    "qfminim(matid(20),30,0)", "qfrep(matid(12),80)",
    "localprec(2*10^6);exp(1/3)",
    "while(1,Str(2^300000))"
  };
  char line[80];
  void *value, *old;
  zp_options o;
  const char *text;
  int i, yes = 0, good = 1;
  double x[4];
  size_t at;
  long left = 1;
  long size;
  FILE *f;

  if (!freopen("selftest.stdout", "w", stdout)) return 99;

  check(evaluate("1", &text) == ZP_NOT_STARTED, "not started");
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
  check(raises("0x+1", "e_SYNTAX") && raises("0b", "e_SYNTAX") && gives("0xfF+0b11", "258"),
        "numbers without digits");
  check(raises("\"a\\", "e_SYNTAX") && raises("[1,\"a\\)", "e_SYNTAX"),
        "a string that does not end");
  check(raises("error(\"mine\")", "e_USER"), "user error");
  good = evaluate("getheap()[1]", &text) == ZP_OK && snprintf(line, sizeof(line), "%s", text);
  good = good && raises("f(x)=for(i=1,3,g(i);while(1,2;my(a,a)));", "e_SYNTAX")
    && gives("getheap()[1]", line);
  check(good, "a line that does not compile leaves nothing behind");
  good = raises("my(a=[1,2]);a[9]=0", "e_COMPONENT") && raises("my(a=[1,2]);a[1]=1/0", "e_INV")
    && raises("my(a=matrix(2,2));a[1,]=[1]", "e_DIM")
    && gives("iferr(my(a=[[1],2]);a[1][4]++,E,1)", "1") && gives("getheap()[1]", line);
  check(good, "a failed assignment leaves nothing behind");
  for (i = 0, good = 1; i < 2000 && good; i++) good = raises("[1,2]^-1/0", "e_TYPE");
  check(good && gives("1+1", "2"), "2000 errors in a row");
  check(zp_run(stack_top, &yes) == ZP_OK && yes, "stack given back");
  check(zp_run(buffers, &left) == ZP_OK && left == 0, "errors leave no buffer behind");
  check(raises("vector(10^7,i,i)", "e_STACK") && gives("1+1", "2"), "stack overflow");
  check(raises("vectorsmall(10^18)", "e_STACK"), "a request past the address space");
  evaluate("f(n)=1+f(n+1)", &text);
  check(raises("f(1)", "e_MISC") && gives("1+1", "2"),
        "endless recursion");
  check(evaluate("allocatemem(20000000)", &text) == ZP_RESIZED && gives("1+1", "2"),
        "stack resized");
  check(zp_run(nested, NULL) == ZP_OK && nested_status == ZP_BUSY, "nested call refused");
  check(zp_run(huge_realloc, NULL) == ZP_ERROR && PARI_SIGINT_block == 0,
        "a failed realloc leaves interrupts unblocked");

  /* blocked: no program, no foreign code, nothing of the host's environment.
   * Compiled out, which shows with `secure` off; then with both barriers. */
  GP_DATA->secure = 0;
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

  /* files: nothing is read, written or looked up */
  f = fopen("selftest.secret", "w"); fputs("\"SECRET\"\n", f); fclose(f);
  for (i = 0, good = 1; i < (int)(sizeof(files)/sizeof(*files)); i++)
  {
    good = raises(files[i], "e_ARCH") && good;
    good = good && !contains(zp_error_message(), "SECRET")
      && !contains(zp_output(), "SECRET");
  }
  check(good, "files: refused");
  f = fopen("selftest.secret", "r");
  good = fread(line, 1, sizeof(line), f) == 9 && !memcmp(line, "\"SECRET\"\n", 9);
  fclose(f); remove("selftest.secret");
  check(good && !exists("marker"), "files: none changed or made");
  GP_DATA->secure = 1;
  check(raises("extern(\"echo > marker\")", "e_MISC")
        && raises("install(\"addii\",\"GG\")", "e_MISC"), "blocked: by secure too");
  check(gives("default(path,\"~:$HOME\");default(path)", "\"~:$HOME\"")
        && gives("default(datadir,\"~\");default(datadir)", "\"~\""),
        "files: no home directory");
  check(raises("default(secure,0)", "e_MISC") && gives("default(secure)", "1")
        && raises("default(logfile,\"marker\")", "e_MISC")
        && raises("default(psfile,\"marker\")", "e_MISC"),
        "secure is on and stays on");

  check(handles(), "handles freed in any order");
  check(zp_eval("[2^100,x]", &value) == ZP_OK && zp_run(free_inside, value) == ZP_OK,
        "a handle freed while PARI runs");

  good = 0;
  check(zp_run(caught_in_block, &good) == ZP_OK && good,
        "an error that is caught leaves interrupts unblocked");

  /* interrupts */
  o = zp_get_options(); o.stack_max = 1000000000;
  check(zp_set_options(o) == ZP_OK, "room for long computations");
#ifdef PARI_POLL_INTERRUPTS
  zp_on_poll(wants_to_stop); stop_at = HUGE_VAL; busy = 1;
  zp_eval("[1,2]", &to_free);
  check(gives("for(i=1,10^8,);17", "17") && asked > 0 && busy && !to_free,
        "the host looks around while PARI runs");
#endif
  for (i = 0; i < (int)(sizeof(loops)/sizeof(*loops)); i++)
  {
    snprintf(line, sizeof(line), "interrupt: %.50s", loops[i]);
    check(stops(loops[i]), line);
  }
  for (i = 0; i < (int)(sizeof(kinds)/sizeof(*kinds)); i++)
  {
    snprintf(line, sizeof(line), "interrupt: %s", kinds[i]);
    check(zp_run(make_operand, (void *)kinds[i]) == ZP_OK && stops(kinds[i]), line);
    zp_run(free_operand, NULL); operand = NULL;
  }
#ifndef PARI_POLL_INTERRUPTS
  check(host_still_handles(SIGINT) && raises("1/0", "e_INV")
        && host_still_handles(SIGINT) && gives("1", "1")
        && host_still_handles(SIGINT), "SIGINT is the host's after each entry");
  to_itself = 1;
  check(stops(loops[0]), "interrupt: in another thread");
  to_itself = 0;
  check(any_moment(), "interrupt: at any moment");
  check(no_copy_behind(), "interrupted assignments leave no copy behind");
  check(no_table_behind(), "an interrupt leaves no tables behind");
  check(whole_after(), "an interrupt leaves variables, lists and maps whole");
  signal(SIGINT, SIG_IGN);
  (void)interrupt_after(0.05);
  check(gives("for(i=1,10^7,);2", "2"), "interrupt: ignored where the host ignores it");
  interrupt_done();
  signal(SIGINT, host_handler);
#endif

  /* numbers in and out, exactly */
  check(operates("+", 9007199254740992., 1, "9007199254740993")
        && operates("-", -0., 1e22, "-10000000000000000000000")
        && operates("/", 6, -4, "-3/2") && operates("%", -7, 3, "2")
        && operates("<", 1, 2, "true") && operates("==", 1, 2, "false"),
        "operators on doubles");
  check(numbers("[2^53-1,-1/2;2^-1074,2^1024-2^971]", x, &at) == ZP_OK
        && x[0] == 9007199254740991. && x[1] == ldexp(1, -1074) && x[2] == -0.5
        && x[3] == DBL_MAX, "exact doubles, by columns");
  check(numbers("[1,2^53+1]", x, &at) == ZP_INEXACT && at == 1
        && numbers("2^-1075", x, &at) == ZP_INEXACT
        && numbers("[1.,2,Mod(1,2)]", x, &at) == ZP_NOT_NUMBER && at == 2
        && gives("1+1", "2"), "numbers that are not doubles");

  /* streams: PARI prints, and nothing reaches the process's stdout */
  check(gives("print(\"leak\");printf(\"%d\",1);warning(\"leak\");1", "1"),
        "streams: printing");
  fflush(stdout);
  f = fopen("selftest.stdout", "r");
  fseek(f, 0, SEEK_END); size = ftell(f); fclose(f);
  check(size == 0, "streams: stdout untouched");
  check(zp_eval("print(\"a\");print1([1,2]);warning(\"b\");1/0", &value) == ZP_ERROR
        && !value && !strncmp(zp_output(), "a\n[1, 2]", 8)
        && contains(zp_error_output(), "b"), "streams: collected, before an error too");
  check(gives("draw(x,y)={plotinit(1,90,90);plotmove(1,x,y);"
              "plotarc(1,x+20,y+30);plotarc(1,x+5,y+6,1);plotbox(1,x+7,y+8)}\n"
              "draw(3,4);plotinit(2,90,90);plotcopy(1,2,10,20);"
              "a=plotexport(\"svg\",2);draw(13,24);a==plotexport(\"svg\",1)", "1")
        && gives("plotkill(1);plotkill(2);kill(draw);kill(a)", ""), "a copied plot");
  check(raises("plotinit(0,9,9);plotdraw(0)", "e_MISC") && gives("plotkill(0)", ""),
        "a drawing that fails");
  /* LeakSanitizer finds what these lose, when the program ends */
  good = raises("plothraw([1,2],[x,3])", "e_TYPE") && raises("plothraw([1,2,3],[1,x,3])", "e_TYPE");
  good = raises("ploth(t=0,1,if(t>1/2,error(\"a\"),t))", "e_USER") && good;
  good = raises("plotinit(1,90,90);plotpointsize(1,x)", "e_TYPE") && good;
  good = raises("plotrecth(1,t=0,1,if(t>1/2,error(\"a\"),t))", "e_USER") && good;
  check(gives("plotkill(1)", "") && good, "an error leaves no tables behind");
  check(raises("printf(\"%5d|%.3f|%\",1,2.5)", "e_MISC") && raises("strprintf(\"%d\",x)", "e_MISC")
        && raises("strprintf(\"%d %y\",1,2)", "e_MISC")
        && gives("strprintf(\"%5d|%.3f|%s\",1,2.5,[x])", "\"    1|2.500|[x]\"")
        && gives("Str(1,\"a\",[x,2/3])", "\"1a[x, 2/3]\""), "a format that fails");
  check(calls("gcd", 2, ZP_OK, "6") && calls("gcd", 1, ZP_OK, "12")
        && calls("gcd", 0, ZP_BAD_CALL, NULL) && calls("isprime", 1, ZP_OK, "0")
        && calls("nofunction", 1, ZP_NO_FUNCTION, NULL)
        && calls("sum", 2, ZP_NO_FUNCTION, NULL)
        && calls("_.zk", 1, ZP_ERROR, NULL), "calls by name");
  check(raises("call(\"_parfor_worker\",[[1,2],3])", "e_NOTFUNC")
        && raises("call(\"_polclass_worker\",[1,2,3])", "e_NOTFUNC")
        && gives("call(\"_+_\",[1,2])", "3"), "helpers of PARI");
  check(raises("znconreychar([1,2,3,4,5],1)", "e_TYPE"), "a vector that is no structure");
  check(gives("primecertisvalid([[5,1,1,1,[7,8]],2^200])", "0")
        && gives("primecertisvalid([7,[2,Vecsmall([3,2,3])]])", "0")
        && gives("primecertisvalid([7,[2,[3,2,3]]])", "1")
        && gives("primecertisvalid([7,[2,[3,2,5]]])", "0")
        && gives("primecertisvalid([7,[1]])", "0")
        && raises("primecertexport([[5,1,1,1,[7]]])", "e_TYPE")
        && gives("primecertisvalid(primecert(2^89-1))", "1")
        && gives("primecertisvalid(primecert(10^15+37,1))", "1"),
        "a certificate that is none");
  check(zp_eval("default(linewrap,60);default(linewrap,0);print(1)", &value) == ZP_OK
        && contains(zp_output(), "1\n"), "streams: after line wrapping");

  /* the C stack */
  for (i = 0, good = 1; i < 3; i++)
  {
    zp_c_stack(i == 0 ? 1 : 200000 * i);
    good = raises("f(1)", "e_MISC") && good;
  }
  check(good && gives("1+1", "2"), "a small C stack");
  good = raises("v=[t];for(i=1,24,v=subst(v,t,v));v", "e_MISC");
  good = raises("v=[t];for(i=1,24,v=subst(v,t,v));Str(v)", "e_MISC") && good;
  good = raises("v=[t];for(i=1,24,v=subst(v,t,v));v==v+0", "e_MISC") && good;
  check(good && gives("kill(v)", ""), "deep values");

  for (i = 0, good = 1; i < 3; i++)
  {
    zp_eval("7", &old);
    zp_stop();
    good = good && !zp_is_live(old) && evaluate("1", &text) == ZP_NOT_STARTED
      && zp_start(4000000, 64000000) == ZP_OK && gives("bnfinit(x^2+23).no", "3");
    good = good && zp_text(old, &text) == ZP_STALE && !*text
      && zp_elements(old, &value, 1) == ZP_STALE && !value
      && zp_numbers(old, x, NULL, &at) == ZP_STALE && gives("1+1", "2");
    zp_free(old);
  }
  check(good, "stop and start again, with a handle from before");
  {
    /* found by fuzzing. They only stopped PARI, after another input had filled a
     * cache for modular forms */
    static const char *found[] = {
      "5^..\r\\.13", "'setrand", "7^^^^^^^^^^^^^^^^^^.\r\\.\f21213",
      "\222\315alir-exportsmy", "6.0\\.^5\r"
    };
    for (i = 0, good = 1; i < 5; i++)
    {
      good = good && gives("mfdim([96,4])", "56") && evaluate(found[i], &text) != ZP_BUSY;
      zp_stop(); good = good && zp_start(4000000, 64000000) == ZP_OK;
      zp_stop(); good = good && zp_start(4000000, 64000000) == ZP_OK;
    }
  }
  check(good, "stop and start again after modular forms");
  good = gives("f(~v)=v[1]\nv=[1,2^99];f(~v)", "1");
  zp_stop(); good = good && zp_start(4000000, 64000000) == ZP_OK;
  check(good, "stop and start again after an argument passed by reference");
  evaluate("?sin", &text); good = !contains(zp_output(), "mine");
  good = good && gives("addhelp(sin,\"mine 1\");addhelp(sin,\"mine 2\")", "")
    && evaluate("?sin", &text) == ZP_OK && contains(zp_output(), "mine 2");
  zp_stop(); good = good && zp_start(4000000, 64000000) == ZP_OK;
  evaluate("?sin", &text);
  check(good && contains(zp_output(), "sin(x)"), "stop and start again after addhelp()");
  for (i = 0, good = 1; i < 2; i++)
  {
    good = good && gives("#Str(Pi)", "39") && gives("default(realprecision,50);#Str(Pi)", "51");
    zp_stop(); good = good && zp_start(4000000, 64000000) == ZP_OK;
  }
  check(good, "a start has the default precision, and can change it");
  zp_stop();
  check(zp_start(600000, 0) == ZP_OK && gives("2^100+1", "1267650600228229401496703205377"),
        "start with a small stack");
  zp_stop(); zp_start(4000000, 64000000);
#ifndef _WIN32
  /* open a page of the unused stack: a reset closes it again */
  {
    void *page = (void *)pari_mainstack->vbot;
    int ends[2];
    good = !pipe(ends) && !mprotect(page, (size_t)sysconf(_SC_PAGESIZE), PROT_READ)
      && gives("1+1", "2") && write(ends[1], page, 1) == 1;
    check(good, "a stack that did not grow is left alone");
    good = gives("#vector(10^6,i,i)", "1000000") && write(ends[1], page, 1) < 0
      && pari_mainstack->size == pari_mainstack->rsize;
    check(good, "a stack that grew is given back");
    close(ends[0]); close(ends[1]);
  }
#endif
  /* options */
  o = zp_get_options();
  check(o.stack == 4000000 && o.stack_max >= 64000000 && o.stack_max < 64100000
        && o.precision == 38, "options in force");
  zp_eval("[x^2+1/3,Pi]", &value);
  o.stack = 1000000; o.stack_max = 4000000000; o.precision = 50;
  size = (long)in_use();
  check(zp_set_options(o) == ZP_OK && zp_text(value, &text) == ZP_OK
        && !strncmp(text, "[x^2 + 1/3, 3.14159", 19), "options changed, handle kept");
  check((long)in_use() - size < 100000000, "memory of the largest stack");
  zp_free(value);
  check(gives("Pi", "3.1415926535897932384626433832795028841971693993751"),
        "precision");
  check(zp_get_options().stack == 1000000
        && zp_get_options().stack_max >= 4000000000, "options read back");
  o.stack_max = ~(size_t)0 / 64;
  check(zp_set_options(o) == ZP_OK && zp_get_options().stack_max < o.stack_max
        && gives("1+1", "2"), "a stack no system has");
  o.stack = 4000000; o.stack_max = 64000000; o.precision = 38;
  check(zp_set_options(o) == ZP_OK && gives("1+1", "2"), "options set back");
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
