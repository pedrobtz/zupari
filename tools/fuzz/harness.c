/* libFuzzer target: GP source text, as pari() gets it.
 *
 * The oracle is a round trip: an exact value is printed, the text is evaluated
 * again, and the two values must be equal. Any crash or sanitizer report is a
 * finding as well. One input gets 64 MB of PARI stack and a fifth of a second of
 * processor time.
 *
 *   clang -fsanitize=fuzzer,address,undefined ...   see .github/workflows/fuzz.yaml
 *   -DSTANDALONE                                    replays the files it is given */
#include "../../src/bridge.h"

#include <ctype.h>
#include <signal.h>
#include <stdint.h>
#include <sys/time.h>

#include "pari.h"
#include "paripriv.h"

/* language/anal.h */
extern entree **varentries;
extern void freeep(entree *ep);

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size);

static volatile sig_atomic_t timing = 0;
static volatile int expired = 0;

/* How PARI itself handles a signal: raise an error, or wait for the end of a
 * critical section, which then raises SIGINT. */
static void
on_time(int sig)
{
  (void)sig;
  if (!timing) return;
  expired = 1;
  if (PARI_SIGINT_block) PARI_SIGINT_pending = SIGINT;
  else { timing = 0; pari_err(e_MISC, "out of time"); }
}

static void
set_timer(int on)
{
  struct itimerval t;
  memset(&t, 0, sizeof(t));
  if (on) { t.it_value.tv_usec = 200000; t.it_interval.tv_usec = 100000; }
  setitimer(ITIMER_PROF, &t, NULL);
}

/* The clock can stop PARI only while PARI runs. */
static zp_status
timed(zp_status status) { timing = 0; return status; }
#define TIMED(entry) (timing = 1, timed(entry))

static void
catch_signals(void)
{
  struct sigaction a;
  memset(&a, 0, sizeof(a));
  a.sa_handler = on_time;
  a.sa_flags = SA_NODEFER; /* the handler is left by a jump */
  sigaction(SIGPROF, &a, NULL);
  sigaction(SIGINT, &a, NULL);
}

/* varhigher("a b") makes a variable that no source text names, and
 * varhigher("x") one that is not x. */
static int
has_name(long v)
{
  entree *ep = varentries[v];
  const char *c = ep->name;
  if (!isalpha((unsigned char)*c)) return 0;
  while (is_keyword_char(*c)) c++;
  return !*c && is_entry(ep->name) == ep;
}

/* Is the text of x the source of an equal value? Not for a real number, which
 * is rounded, nor for values that print with a name of their own. A polynomial
 * whose coefficients are vectors prints as a sum, which is another value. */
static int
exact(GEN x, int inside)
{
  long i, tx = typ(x);
  switch (tx)
  {
    case t_REAL: case t_FFELT: case t_QUAD: case t_ERROR: case t_CLOSURE:
      return 0;
    case t_INT: case t_INFINITY:
      return 1;
    case t_STR: case t_VECSMALL:
      return !inside;
    case t_LIST:
      return !inside && (!list_data(x) || exact(list_data(x), 0));
    case t_VEC: case t_COL: case t_MAT:
      if (inside) return 0;
      break;
    case t_POL: case t_SER:
      if (!has_name(varn(x))) return 0;
      /* fall through */
    default:
      inside = 1;
  }
  for (i = lontyp[tx]; i < lg(x); i++) if (!exact(gel(x,i), inside)) return 0;
  return 1;
}

typedef struct { GEN x, y; int yes; } pair;
static void
exact_body(void *data) { pair *p = (pair *)data; p->yes = exact(p->x, 0); }
static void
equal_body(void *data) { pair *p = (pair *)data; p->yes = gequal(p->x, p->y); }

/* Forget what the input assigned to variables: x must mean x again. */
static void
forget_body(void *data)
{
  long i;
  (void)data;
  for (i = 0; i <= functions_hash_MASK; i++)
  {
    entree *ep;
    for (ep = functions_hash[i]; ep; ep = ep->next)
      if (EpVALENCE(ep) == EpVAR) freeep(ep);
  }
}

static int
run(void (*body)(void *), void *data) { return TIMED(zp_run(body, data)) == ZP_OK; }

/* The text can be too deep or too long to read, which is not a wrong answer */
static int
is_limit(void)
{
  const char *name = zp_error_name(), *message = zp_error_message();
  return expired || !strcmp(name, "e_STACK") || !strcmp(name, "e_MEM")
    || strstr(message, "nested too deeply") || strstr(message, "deep recursion")
    || strstr(message, "memory exhausted");
}

static void
round_trip(const char *code, void *x)
{
  const char *text;
  char *copy;
  void *y = NULL;
  pair p;
  p.x = (GEN)zp_pari_value(x); p.y = NULL; p.yes = 0;
  if (!run(exact_body, &p) || !p.yes) return;
  if (TIMED(zp_text(x, &text)) != ZP_OK) return;
  copy = strdup(text);
  if (run(forget_body, NULL))
  {
    zp_status status = TIMED(zp_eval(copy, &y));
    if (status == ZP_OK && y)
    {
      p.y = (GEN)zp_pari_value(y);
      if (run(equal_body, &p) && !p.yes && !expired)
      {
        fprintf(stderr, "ORACLE: not equal to its own text\n%s\n-> %s\n", code, copy);
        abort();
      }
    }
    else if (status == ZP_OK || (status == ZP_ERROR && !is_limit()))
    {
      fprintf(stderr, "ORACLE: its text has no value: %s %s\n%s\n-> %s\n",
              zp_error_name(), zp_error_message(), code, copy);
      abort();
    }
    zp_free(y);
  }
  free(copy);
}

/* Call a function of PARI's table, which the input chooses, on x. The call must not
 * change x, but for a structure such as an elliptic curve: PARI keeps what it has
 * computed in the last component, a vector. */
static int
has_cache(GEN x)
{ return typ(x) == t_VEC && lg(x) > 1 && typ(gel(x, lg(x)-1)) == t_VEC; }

static void
call_by_name(const uint8_t *data, size_t size, void *x)
{
  static const char *names[2000], *codes[2000];
  size_t i, n = zp_functions(names, codes, 2000), hash = 5381;
  const char *text;
  char *before;
  void *value;
  zp_arg args[3];
  for (i = 0; i < size; i++) hash = hash * 33 + data[i];
  for (i = 0; i < 3; i++)
  {
    memset(args + i, 0, sizeof(*args));
    args[i].kind = ZP_HANDLE;
    args[i].of.handle = x;
  }
  /* R cannot name PARI's own helpers, which do not check what they get. */
  if (!isalpha((unsigned char)*names[hash % n])) return;
  if (TIMED(zp_text(x, &text)) != ZP_OK) return;
  before = strdup(text);
  (void)TIMED(zp_call(names[hash % n], args, (int)(hash / n % 4), &value));
  zp_free(value);
  if (TIMED(zp_text(x, &text)) == ZP_OK && strcmp(text, before) && !expired
      && !has_cache((GEN)zp_pari_value(x)))
  {
    fprintf(stderr, "ORACLE: %s changed its argument\n%s\n-> %s\n",
            names[hash % n], before, text);
    abort();
  }
  free(before);
}

/* A start of PARI takes longer than most inputs. Keep it while an input leaves
 * nothing but variables behind. */
static int
leaves_state(const char *code)
{
  static const char *words[] = {
    "default", "\\", "debug", "export", "addprimes", "removeprimes", "alias",
    "allocatemem", "addhelp", "setrand", "plot", "localprec", "localbitprec"
  };
  size_t i;
  for (i = 0; i < sizeof(words)/sizeof(*words); i++)
    if (strstr(code, words[i])) return 1;
  return expired;
}

int
LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  static int runs = 0;
  char *code;
  void *x;
  if (size > 4096 || memchr(data, 0, size)) return -1;
  code = (char *)malloc(size + 1);
  memcpy(code, data, size); code[size] = 0;
  catch_signals();
  if (zp_start(1000000, 64000000) != ZP_OK) abort();
  expired = 0;
  set_timer(1);
  if (TIMED(zp_eval(code, &x)) == ZP_OK && x && !expired)
  {
    round_trip(code, x);
    if (!expired) call_by_name(data, size, x);
  }
  set_timer(0);
  if (leaves_state(code) || ++runs % 500 == 0 || !run(forget_body, NULL))
    zp_stop();
  free(code);
  return 0;
}

#ifdef STANDALONE
int
main(int argc, char **argv)
{
  int i;
  for (i = 1; i < argc; i++)
  {
    static uint8_t buf[65536];
    FILE *f = fopen(argv[i], "rb");
    size_t n = f ? fread(buf, 1, sizeof(buf), f) : 0;
    if (f) fclose(f);
    LLVMFuzzerTestOneInput(buf, n);
  }
  return 0;
}
#endif
