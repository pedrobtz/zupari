/* See bridge.h. This file includes PARI's headers and no R header. */
#include "bridge.h"

#include <float.h>
#include <limits.h>
#ifndef PARI_POLL_INTERRUPTS
#  include <errno.h>
#  include <pthread.h>
#  include <signal.h>
#endif

#include "pari.h"
#include "paripriv.h"
#include "ticker.h"

/* language/anal.h */
extern THREAD void *PARI_stack_limit;
extern entree *do_alias(entree *ep);

/* Address space for stack_max is reserved, not used, and 1 GB of it is there
 * on every machine R runs on. */
static const zp_options defaults = { 8000000, 1000000000, 38 };

static int started = 0;
static unsigned long starts = 0; /* how often PARI has started */
static int active = 0; /* an entry is running, and `env` is its jump target */
static sigjmp_buf env;
enum { JUMP_RESIZED = -1, JUMP_ERROR = 1, JUMP_INTERRUPT = 2 };

/* What the caller holds. The value is a copy that does not depend on PARI's
 * stack, and belongs to one start of PARI. */
typedef struct handle {
  GEN value;
  unsigned long start;
  struct handle *next; /* in `waiting` */
} handle;
static handle *waiting = NULL; /* to be freed when the running entry ends */

static char *result = NULL; /* malloc'ed; owned here until the next entry */
static int no_memory = 0;
static zp_status refusal = ZP_OK; /* why refuse() was called */
static char error_name[32];
static char *error_message = NULL;
static int in_handler = 0;
static size_t c_stack = 0; /* for the next entry; 0: not known */

static struct { char *s; size_t used, size; } printed[2];

/*********************************************************************/
/*                            INTERRUPTS                             */
/*********************************************************************/
static volatile sig_atomic_t interrupted = 0;
static volatile sig_atomic_t may_jump = 0; /* body() runs, and nothing else */

#ifdef PARI_POLL_INTERRUPTS
/* PARI calls this, in new_chunk() for the most part, after the ticker has set
 * win32ctrlc. An answer can wait for the next tick. */
static int (*wants_to_stop)(void) = NULL;

static void
on_poll(void)
{
  const size_t room = 200000; /* of C stack, for the host's check */
  char here;
  if (!may_jump || PARI_SIGINT_block || !wants_to_stop) return;
  if (PARI_stack_limit
      && (size_t)labs((long)(&here - (char *)PARI_stack_limit)) < room) return;
  if (!wants_to_stop()) return;
  may_jump = 0; interrupted = 1;
  siglongjmp(env, JUMP_INTERRUPT);
}

static void
take_interrupts(void)
{ win32ctrlc = 0; ticker_start(&win32ctrlc); }
static void
give_back_interrupts(void)
{ ticker_stop(); win32ctrlc = 0; }

void
zp_on_poll(int (*f)(void)) { wants_to_stop = f; }
#else
static struct sigaction host_action;
static int taken = 0;
static pthread_t entry_thread;

/* PARI defers a signal while it holds a lock or changes what outlives the
 * computation: BLOCK_SIGINT_END raises it again. A jump leaves no iferr() a
 * chance to catch it. */
static void
on_sigint(int sig)
{
  if (!pthread_equal(pthread_self(), entry_thread))
  { /* any thread can get it, and only one can jump */
    int saved = errno;
    (void)pthread_kill(entry_thread, sig);
    errno = saved; return;
  }
  interrupted = 1;
  if (!may_jump) return;
  if (PARI_SIGINT_block) { PARI_SIGINT_pending = sig; return; }
  may_jump = 0;
  siglongjmp(env, JUMP_INTERRUPT);
}

static void
take_interrupts(void)
{
  struct sigaction mine;
  entry_thread = pthread_self();
  taken = !sigaction(SIGINT, NULL, &host_action)
          && ((host_action.sa_flags & SA_SIGINFO)
              || host_action.sa_handler != SIG_IGN);
  if (!taken) return;
  mine.sa_handler = on_sigint;
  sigemptyset(&mine.sa_mask);
  mine.sa_flags = SA_NODEFER; /* the handler is left by a jump */
  taken = !sigaction(SIGINT, &mine, NULL);
}
static void
give_back_interrupts(void)
{ if (taken) (void)sigaction(SIGINT, &host_action, NULL); }

void
zp_on_poll(int (*f)(void)) { (void)f; }
#endif

/*********************************************************************/
/*                     OUTPUT, ERRORS AND RECOVERY                   */
/*********************************************************************/
/* PARI prints. Called with PARI frames live, so the text waits here. */
static void
on_output(int err, const char *s, size_t n)
{
  size_t need = printed[err].used + n + 1;
  if (need > printed[err].size)
  {
    size_t size = 2 * need;
    char *t;
    BLOCK_SIGINT_START
    t = (char *)realloc(printed[err].s, size);
    if (t) { printed[err].s = t; printed[err].size = size; }
    BLOCK_SIGINT_END
    if (!t) { no_memory = 1; return; }
  }
  memcpy(printed[err].s + printed[err].used, s, n);
  printed[err].used += n;
  printed[err].s[printed[err].used] = 0;
}

static void
keep(char **slot, const char *s)
{
  size_t n = strlen(s) + 1;
  BLOCK_SIGINT_START
  free(*slot);
  *slot = (char *)malloc(n);
  if (*slot) memcpy(*slot, s, n);
  else no_memory = 1;
  BLOCK_SIGINT_END
}

/* Where a syntax error is: the next characters of the source text. */
static void
add_place(const char *at)
{
  const size_t most = 40;
  size_t n = strlen(at), m;
  char *t;
  if (!n || !error_message) return;
  if (n > most)
  { /* not inside a character of UTF-8 */
    n = most;
    while (n && ((unsigned char)at[n] & 0xC0) == 0x80) n--;
  }
  m = strlen(error_message);
  BLOCK_SIGINT_START
  t = (char *)malloc(m + n + 16);
  if (t)
  {
    snprintf(t, m + n + 16, "%s, at \"%.*s\"", error_message, (int)n, at);
    free(error_message); error_message = t;
  }
  else no_memory = 1;
  BLOCK_SIGINT_END
}

/* PARI calls this when an error is raised and no iferr() catches it, before it
 * unwinds. Formatting can raise another error, which comes back here. */
static int
on_error(GEN e)
{
  char *s;
  if (in_handler || refusal != ZP_OK) return 0;
  in_handler = 1;
  snprintf(error_name, sizeof(error_name), "%s", numerr_name(err_get_num(e)));
  if (err_get_num(e) == e_STACK)
  { /* PARI's own message tells the user to change a GP default */
    char buf[160];
    size_t limit = pari_mainstack->vsize? pari_mainstack->vsize
                                        : pari_mainstack->rsize;
    snprintf(buf, sizeof(buf), "the PARI stack overflows: its limit is %.0f "
             "bytes, and pari_options(stack_max = ) raises it",
             (double)limit);
    keep(&error_message, buf);
  }
  else
  {
    s = pari_err2str(e);
    keep(&error_message, s);
    pari_free(s);
    if (err_get_num(e) == e_SYNTAX) add_place((const char *)gmael(e,3,1));
  }
  in_handler = 0;
  return 0; /* not handled: unwind through on_recover() */
}

/* Where PARI goes when it abandons an evaluation: numerr > 0 after an error,
 * < 0 after resizing its stack. Must not return. */
static void
on_recover(long numerr)
{ siglongjmp(env, numerr < 0 ? JUMP_RESIZED : JUMP_ERROR); }

static void
clear(void)
{
  int i;
  free(result); result = NULL;
  free(error_message); error_message = NULL;
  error_name[0] = 0;
  for (i = 0; i < 2; i++)
  {
    free(printed[i].s); printed[i].s = NULL;
    printed[i].used = printed[i].size = 0;
  }
  no_memory = in_handler = 0;
  refusal = ZP_OK;
}

zp_status
zp_start(size_t stack, size_t stack_max)
{
  if (started) return ZP_OK;
  clear();
  /* Set first: pari_init_opts() can already raise an error. */
  cb_pari_err_recover = on_recover;
  cb_pari_output = on_output;
  if (!stack && !stack_max)
  { stack = defaults.stack; stack_max = defaults.stack_max; }
  if (sigsetjmp(env, 0)) return ZP_NO_MEMORY;
  /* Neither INIT_SIGm nor INIT_JMPm: signals and recovery are not PARI's. */
  /* A start needs more than the smallest stack allowed: a table of primes. */
  pari_init_opts(stack < defaults.stack ? defaults.stack : stack, 0, INIT_DFTm);
  if (stack_max || stack < defaults.stack) paristack_setsize(stack, stack_max);
  cb_pari_err_handle = on_error;
#ifdef PARI_POLL_INTERRUPTS
  cb_pari_sigint = on_poll;
#endif
  GP_DATA->breakloop = 0;
  GP_DATA->secure = 1;
  DEBUGMEM = 0; /* or each growth of the stack is a warning */
  started = 1; starts++;
  return ZP_OK;
}

int
zp_stop(void)
{
  if (active) return 0;
  clear();
  if (!started) return 1;
  started = 0;
  /* pari_close() would reset R's signal handlers. */
  if (!sigsetjmp(env, 0)) pari_close_opts(INIT_DFTm);
  return 1;
}

void
zp_c_stack(size_t room) { c_stack = room; }

/* PARI refuses to recurse past a limit measured from base. */
static void
limit_recursion(char *base)
{
  size_t room = c_stack;
  c_stack = 0;
  if (!room)
  {
    PARI_stack_limit = NULL;
    pari_stackcheck_init(base);
    if (!PARI_stack_limit) return;
    room = (size_t)(base - (char *)PARI_stack_limit);
  }
  pari_stackcheck_set(base, room);
}

static void
release(handle *h)
{
  if (zp_is_live(h)) gunclone_deep(h->value);
  free(h);
}

zp_status
zp_run(void (*body)(void *), void *data)
{
  struct gp_context saved;
  volatile int phase = 0;
  volatile zp_status status = ZP_OK;
  volatile long buffers;
  int jumped;

  if (!started) return ZP_NOT_STARTED;
  if (active) return ZP_BUSY;
  if (!pari_mainstack->top) return ZP_NO_MEMORY; /* see options_body() */
  active = 1;
  clear();
#ifdef __GNUC__
  limit_recursion((char *)__builtin_frame_address(0));
#else
  limit_recursion((char *)&jumped);
#endif
  gp_context_save(&saved);
  buffers = pari_buffers_count();
  interrupted = may_jump = 0;
  PARI_SIGINT_block = PARI_SIGINT_pending = 0;
  take_interrupts();
  jumped = sigsetjmp(env, 0);
  if (phase == 0)
  {
    phase = 1;
    may_jump = 1;
    if (!interrupted) body(data);
  }
  else if (phase == 1)
    status = jumped == JUMP_RESIZED ? ZP_RESIZED
           : jumped == JUMP_INTERRUPT ? ZP_INTERRUPTED : ZP_ERROR;
  may_jump = 0;
  if (phase == 1)
  {
    phase = 2;
    PARI_SIGINT_block = PARI_SIGINT_pending = 0; /* an error can leave them */
    if (status == ZP_INTERRUPTED)
    { /* as PARI does after an error, before it jumps */
      evalstate_reset(); killallfiles();
    }
    if (status == ZP_ERROR || status == ZP_INTERRUPTED)
      gp_context_restore(&saved);
    else if (status == ZP_RESIZED) tmp_restore(saved.file.file);
    pari_buffers_release(buffers);
    set_avma(pari_mainstack->top);
    /* only a stack that grew: it maps the whole of stack_max again */
    if (pari_mainstack->top && pari_mainstack->size != pari_mainstack->rsize)
      parivstack_reset();
  }
  else
  { /* the cleanup itself failed: the stack could not be given back */
    status = ZP_ERROR;
    set_avma(pari_mainstack->top);
  }
  pari_scratch_release();
  give_back_interrupts();
  active = 0;
  while (waiting)
  {
    handle *h = waiting;
    waiting = h->next; release(h);
  }
  if (interrupted) return ZP_INTERRUPTED;
  if (status == ZP_ERROR && !error_name[0])
  { /* PARI left without an error, as breakpoint() does */
    snprintf(error_name, sizeof(error_name), "e_MISC");
    keep(&error_message, "the evaluation was abandoned");
  }
  if (no_memory) return ZP_NO_MEMORY;
  return refusal != ZP_OK ? refusal : status;
}

int
zp_is_live(void *value)
{ return value && started && ((handle *)value)->start == starts; }

void *
zp_pari_value(void *value) { return ((handle *)value)->value; }

/* Put a handle for z into *slot. No interrupt comes between the copy and its
 * owner. */
static void
give(void **slot, GEN z)
{
  handle *h;
  GEN copy;
  BLOCK_SIGINT_START
  copy = gclone(z);
  h = (handle *)malloc(sizeof(*h));
  if (h) { h->value = copy; h->start = starts; h->next = NULL; *slot = h; }
  else gunclone_deep(copy);
  BLOCK_SIGINT_END
  if (!h) pari_err(e_MEM);
}
static void
give_value(void **slot, GEN z) { give(slot, simplify_shallow(z)); }

typedef struct { const char *code; void *value; } eval_args;

static void
eval_body(void *data)
{
  eval_args *a = (eval_args *)data;
  GEN z = gp_read_str_multiline(a->code, NULL);
  if (z != gnil) give_value(&a->value, z);
}

zp_status
zp_eval(const char *code, void **value)
{
  eval_args a;
  zp_status status;
  a.code = code; a.value = NULL;
  status = zp_run(eval_body, &a);
  if (status != ZP_OK) { zp_free(a.value); a.value = NULL; }
  *value = a.value;
  return status;
}

/* Leave the entry with a status of the bridge's own, and a message. */
static void
refuse(zp_status status, const char *message)
{
  keep(&error_message, message);
  refusal = status;
  pari_err(e_MISC, "%s", message);
}

static GEN
value_of(void *value)
{
  if (!zp_is_live(value)) refuse(ZP_STALE, "a handle from before PARI's stop");
  return ((handle *)value)->value;
}

/* A whole double. */
static GEN
double_to_int(double x)
{
  GEN m;
  long e;
  if (x == 0) return gen_0; /* and -0 */
  m = mantissa_real(dbltor(x), &e); /* x = m / 2^e */
  return shifti(m, -e);
}

/* Exact: the smallest precision has more bits than a double. */
static GEN
double_to_real(double x, long prec)
{ return x == 0 ? real_0(prec) : rtor(dbltor(x), prec); }

static GEN
decimal_to_real(const char *s, long prec)
{
  int negative = *s == '-';
  GEN z;
  if (*s == '-' || *s == '+') s++;
  /* strtor() takes a higher precision for a long text */
  z = rtor(strtor(s, prec), prec);
  return negative ? negr(z) : z;
}

static GEN
source_to_value(const char *s)
{
  GEN z = gp_read_str_multiline(s, NULL);
  if (z == gnil) refuse(ZP_NO_VALUE, "no value");
  return z; /* PARI's compiler made it a copy of any variable */
}

static GEN arg_value(const zp_arg *x);

static GEN
arg_entry(const zp_arg *x, size_t i)
{
  long prec = x->digits ? ndec2prec(x->digits) : 0;
  switch (x->kind)
  {
    case ZP_INTEGERS: return stoi(x->of.integers[i]);
    case ZP_DOUBLES: return prec ? double_to_real(x->of.doubles[i], prec)
                                 : double_to_int(x->of.doubles[i]);
    case ZP_DECIMALS: return decimal_to_real(x->of.strings[i], prec);
    case ZP_SOURCE: return source_to_value(x->of.strings[i]);
    case ZP_LIST: return arg_value(x->of.items + i);
    default: return value_of(x->of.handle);
  }
}

static GEN
arg_value(const zp_arg *x)
{
  size_t i, j, k = 0;
  GEN z;
  switch (x->shape.form)
  {
    case ZP_VECTOR:
      z = cgetg((long)x->shape.n + 1, t_VEC);
      for (i = 0; i < x->shape.n; i++) gel(z,i+1) = arg_entry(x, i);
      return z;
    case ZP_MATRIX:
      z = cgetg((long)x->shape.cols + 1, t_MAT);
      for (j = 0; j < x->shape.cols; j++)
      {
        GEN c = cgetg((long)x->shape.rows + 1, t_COL);
        for (i = 0; i < x->shape.rows; i++) gel(c,i+1) = arg_entry(x, k++);
        gel(z,j+1) = c;
      }
      return z;
    default:
      return arg_entry(x, 0);
  }
}

typedef struct {
  const char *op;
  const zp_arg *x;
  int n;
  void *value;
  int answer;
} operate_args;

static void
value_body(void *data)
{
  operate_args *a = (operate_args *)data;
  give_value(&a->value, arg_value(a->x));
}

static zp_status
run_for_value(void (*body)(void *), operate_args *a, void **value)
{
  zp_status status = zp_run(body, a);
  if (status != ZP_OK) { zp_free(a->value); a->value = NULL; }
  *value = a->value;
  return status;
}

zp_status
zp_value(const zp_arg *x, void **value)
{
  operate_args a = { NULL, NULL, 1, NULL, 0 };
  a.x = x;
  return run_for_value(value_body, &a, value);
}

static GEN power(GEN x, GEN y) { return gpow(x, y, precreal); }
static GEN absolute(GEN x) { return gabs(x, precreal); }
static GEN sign(GEN x) { return stoi(gsigne(x)); }

static const struct { const char *name; GEN (*f)(GEN); } unary[] = {
  {"-", gneg}, {"abs", absolute}, {"floor", gfloor}, {"ceil", gceil},
  {"truncate", gtrunc}, {"sign", sign}
};
static const struct { const char *name; GEN (*f)(GEN, GEN); } binary[] = {
  {"+", gadd}, {"-", gsub}, {"*", gmul}, {"/", gdiv}, {"^", power},
  {"%", gmod}, {"\\", gdivent}
};
static const struct { const char *name; GEN (*f)(GEN, GEN); } comparison[] = {
  {"==", geq}, {"!=", gne}, {"<", glt}, {"<=", gle}, {">", ggt}, {">=", gge}
};

static void
operate_body(void *data)
{
  operate_args *a = (operate_args *)data;
  GEN x = arg_value(a->x), y = a->n == 2 ? arg_value(a->x + 1) : NULL;
  size_t i;
  if (!y)
  {
    for (i = 0; i < numberof(unary); i++)
      if (!strcmp(a->op, unary[i].name))
      { give_value(&a->value, unary[i].f(x)); return; }
  }
  else
  {
    for (i = 0; i < numberof(binary); i++)
      if (!strcmp(a->op, binary[i].name))
      { give_value(&a->value, binary[i].f(x, y)); return; }
    for (i = 0; i < numberof(comparison); i++)
      if (!strcmp(a->op, comparison[i].name))
      { a->answer = !gequal0(comparison[i].f(x, y)); return; }
  }
  pari_err(e_MISC, "unknown operator");
}

zp_status
zp_operate(const char *op, const zp_arg *x, int n, void **value, int *answer)
{
  operate_args a = { NULL, NULL, 0, NULL, 0 };
  zp_status status;
  a.op = op; a.x = x; a.n = n;
  status = run_for_value(operate_body, &a, value);
  *answer = a.answer;
  return status;
}

/* How GP's help writes a call, such as "isprime(x,{flag=0})", or the name. */
static const char *
usage(entree *ep)
{
  const char *name = ep->name, *end;
  size_t n = strlen(name);
  if (!strncmp(name, "_.", 2)) return name + 1;
  if (ep->help && !strncmp(ep->help, name, n) && ep->help[n] == '('
      && (end = strstr(ep->help, "): ")))
    return stack_sprintf("%.*s", (int)(end + 1 - ep->help), ep->help);
  return name;
}

/* What does not return to its caller, or asks who that is. */
static int
is_control(const char *name)
{
  static const char *names[] = { "break", "next", "return", "self" };
  size_t i;
  for (i = 0; i < numberof(names); i++) if (!strcmp(name, names[i])) return 1;
  return 0;
}

static entree *
find_function(const char *name)
{
  int member = !strncmp(name, "_.", 2);
  const char *shown = member ? name + 2 : name;
  entree *ep = is_entry(name);
  if (ep) ep = do_alias(ep);
  if (!ep || EpVALENCE(ep) == EpNEW)
    refuse(ZP_NO_FUNCTION, stack_sprintf("PARI has no %sfunction \"%s\"",
                                         member ? "member " : "", shown));
  if (EpVALENCE(ep) == EpVAR)
  {
    if (!ep->value || typ((GEN)ep->value) != t_CLOSURE)
      refuse(ZP_NO_FUNCTION,
             stack_sprintf("\"%s\" is a variable and not a function", shown));
  }
  else if (!ep->value || !ep->code || is_control(ep->name))
    refuse(ZP_NO_FUNCTION, stack_sprintf("\"%s\" is a part of the GP language, "
           "which only pari() can evaluate", shown));
  return ep;
}

/* One argument in the codes of a function: see "The prototype" in PARI's
 * libpari manual, and parseproto() in language/compile.c. */
typedef struct {
  char code;
  int optional;
  int rest; /* all the arguments from here on */
  int late; /* comes after one that PARI fills in */
} parameter;

static int
next_parameter(const char **codes, parameter *a)
{
  const char *p = *codes;
  while (*p && strchr("CpbPf", *p)) p++; /* PARI fills these in */
  a->late = p != *codes;
  if (!*p || *p == '\n') return 0;
  a->optional = *p == 'D';
  a->rest = 0;
  if (*p == 'D' && strchr("G&WVIEJnPrs", p[1])) { a->code = p[1]; p += 2; }
  else if (*p == 'D')
  { /* Ddefault,code, */
    p = strchr(p, ',') + 1;
    a->code = *p; p += 2;
  }
  else
  {
    a->code = *p++;
    if (a->code == 'V' && *p == '=') p += 2; /* V=G, one argument: x = a */
    else if (*p == '*') { a->rest = 1; p++; }
  }
  *codes = p;
  return 1;
}

/* Why an argument with this code cannot come from R, or NULL. */
static const char *
not_a_value(char code)
{
  switch (code)
  {
    case 'V': case 'E': case 'I': case 'J':
      return "GP code to run";
    case 'W': case '&':
      return "a GP variable to change";
    default:
      return NULL;
  }
}

static int
is_given(const zp_arg *x, long n, long i)
{ return i < n && x[i].kind != ZP_MISSING; }

/* Check n arguments, the last of them given, against the codes of a built-in
 * function. */
static void
check_call(entree *ep, const zp_arg *x, long n)
{
  const char *why, *codes = ep->code;
  long least = 0, most = 0, skipped = 0, rest = 0;
  parameter a;
  if (*codes && strchr("vilum", *codes)) codes++; /* the type of the result */
  while (!rest && next_parameter(&codes, &a))
  {
    why = not_a_value(a.code);
    if (why && !a.optional)
      refuse(ZP_NO_FUNCTION, stack_sprintf("%s takes %s: write the call as text "
             "for pari()", usage(ep), why));
    if (a.late) /* PARI makes no closure of it */
      refuse(ZP_NO_FUNCTION, stack_sprintf("%s cannot be called by name: write "
             "the call as text for pari()", usage(ep)));
    if (why && is_given(x, n, most))
      refuse(ZP_BAD_CALL, stack_sprintf("argument %ld of %s is %s: write the "
             "call as text for pari()", most + 1, usage(ep), why));
    rest = a.rest;
    do
    { /* once, or for each of the rest */
      if (most < n && !a.optional && !is_given(x, n, most) && !skipped)
        skipped = most + 1;
      if (!rest || most < n) most++;
    } while (rest && most < n);
    if (!a.optional && !rest) least = most;
  }
  if (n < least || n > most)
  {
    if (rest) why = stack_sprintf("at least %ld", least);
    else if (least == most) why = stack_sprintf("%ld", least);
    else why = stack_sprintf("%ld to %ld", least, most);
    refuse(ZP_BAD_CALL, stack_sprintf("%s takes %s argument%s, not %ld",
           usage(ep), why, least == 1 && most == 1 ? "" : "s", n));
  }
  if (skipped)
    refuse(ZP_BAD_CALL, stack_sprintf("argument %ld of %s cannot be left out",
                                      skipped, usage(ep)));
}

static void
call_body(void *data)
{
  operate_args *a = (operate_args *)data;
  entree *ep = find_function(a->op);
  long i, arity, n = a->n;
  int builtin = EpVALENCE(ep) != EpVAR;
  GEN z, f, args;

  while (n && a->x[n-1].kind == ZP_MISSING) n--;
  if (builtin) check_call(ep, a->x, n);
  args = cgetg(n + 1, t_VEC);
  for (i = 0; i < n; i++)
  {
    /* A function that GP code defined may change its argument, f(~x). */
    z = is_given(a->x, n, i) ? arg_value(a->x + i) : NULL;
    gel(args,i+1) = z && !builtin && a->x[i].kind == ZP_HANDLE ? gcopy(z) : z;
  }
  if (!builtin)
  { /* an argument can have been text that defines it again, or kills it */
    ep = find_function(a->op);
    builtin = EpVALENCE(ep) != EpVAR;
  }
  f = builtin ? strtofunction(ep->name) : gcopy((GEN)ep->value);
  arity = closure_arity(f);
  if (closure_is_variadic(f) && lg(args) - 1 >= arity)
  { /* the last one is the vector of the rest */
    GEN all = cgetg(arity + 1, t_VEC);
    for (i = 1; i < arity; i++) gel(all,i) = gel(args,i);
    gel(all,arity) = cgetg(lg(args) - arity + 1, t_VEC);
    for (; i < lg(args); i++)
    {
      if (!gel(args,i))
        refuse(ZP_BAD_CALL, stack_sprintf("argument %ld of %s cannot be left out",
                                          i, a->op));
      gmael(all,arity,i-arity+1) = gel(args,i);
    }
    args = all;
  }
  if (lg(args) - 1 > arity)
    refuse(ZP_BAD_CALL, stack_sprintf("%s takes at most %ld argument%s, not %ld",
                                      a->op, arity, arity == 1 ? "" : "s", n));
  z = closure_callgenvec(f, args);
  if (z && z != gnil) give_value(&a->value, z);
}

zp_status
zp_call(const char *name, const zp_arg *x, int n, void **value)
{
  operate_args a = { NULL, NULL, 0, NULL, 0 };
  a.op = name; a.x = x; a.n = n;
  return run_for_value(call_body, &a, value);
}

size_t
zp_functions(const char **names, const char **codes, size_t n)
{
  size_t count = 0;
  long i;
  entree *ep;
  if (!started) return 0;
  for (i = 0; i <= functions_hash_MASK; i++)
    for (ep = functions_hash[i]; ep; ep = ep->next)
    {
      if (!EpSTATIC(ep)) continue;
      if (count < n) { names[count] = ep->name; codes[count] = ep->code; }
      count++;
    }
  return count;
}

/* The entries of a list, or x itself. NULL: an empty list. */
static GEN
entries(GEN x)
{ return typ(x) == t_LIST && list_typ(x) == t_LIST_RAW ? list_data(x) : x; }

zp_shape
zp_shape_of(void *value)
{
  zp_shape s = { ZP_SCALAR, 1, 1, 1 };
  GEN x = entries(((handle *)value)->value);
  if (!x) { s.form = ZP_VECTOR; s.n = 0; return s; }
  switch (typ(x))
  {
    case t_VEC: case t_COL: case t_VECSMALL:
      s.form = ZP_VECTOR;
      s.n = (size_t)(lg(x) - 1);
      break;
    case t_MAT:
      s.form = ZP_MATRIX;
      s.cols = (size_t)(lg(x) - 1);
      s.rows = s.cols ? (size_t)(lg(gel(x,1)) - 1) : 0;
      s.n = s.rows * s.cols;
      break;
    default: break;
  }
  return s;
}

typedef struct { void *x; void **items; size_t n; } elements_args;

static void
elements_body(void *data)
{
  elements_args *a = (elements_args *)data;
  GEN x = entries(value_of(a->x));
  size_t i;
  if (!x) return;
  if (!is_matvec_t(typ(x)) && typ(x) != t_VECSMALL)
  { give_value(&a->items[0], x); return; }
  for (i = 0; i < a->n; i++)
    give(&a->items[i], typ(x) == t_VECSMALL ? stoi(x[i+1]) : gel(x,i+1));
}

zp_status
zp_elements(void *value, void **items, size_t n)
{
  elements_args a;
  zp_status status;
  size_t i;
  a.x = value; a.items = items; a.n = n;
  for (i = 0; i < n; i++) items[i] = NULL;
  status = zp_run(elements_body, &a);
  if (status != ZP_OK)
    for (i = 0; i < n; i++) { zp_free(items[i]); items[i] = NULL; }
  return status;
}

/* x = m * 2^e with m odd fits if m has at most 53 bits, and both ends of it are
 * inside the range of a double, subnormal numbers included. */
static zp_status
exact_double(GEN x, double *out)
{
  long e = 0, v, bits;
  GEN m;
  switch (typ(x))
  {
    case t_INT: m = x; break;
    case t_FRAC:
      m = gel(x,1); v = vali(gel(x,2));
      if (expi(gel(x,2)) != v) return ZP_INEXACT;
      e = -v;
      break;
    case t_REAL:
      if (!signe(x)) { m = gen_0; break; }
      m = mantissa_real(x, &e); e = -e;
      break;
    default: return ZP_NOT_NUMBER;
  }
  if (!signe(m)) { *out = 0; return ZP_OK; }
  v = vali(m); e += v; m = shifti(m, -v);
  bits = expi(m) + 1;
  if (bits > DBL_MANT_DIG || e < DBL_MIN_EXP - DBL_MANT_DIG
      || e + bits > DBL_MAX_EXP) return ZP_INEXACT;
  /* in two parts, for a long of 32 bits */
  *out = ldexp((double)itou(absi_shallow(shifti(m, -26))), 26)
       + (double)itou(absi_shallow(remi2n(m, 26)));
  *out = ldexp(signe(m) < 0 ? -*out : *out, (int)e);
  return ZP_OK;
}

typedef struct {
  void *x;
  double *doubles;
  int *integers;
  size_t at;
  zp_status status;
} numbers_args;

static void
numbers_body(void *data)
{
  numbers_args *a = (numbers_args *)data;
  GEN x = entries(value_of(a->x));
  zp_shape s = zp_shape_of(a->x);
  for (; a->at < s.n; a->at++)
  {
    pari_sp av = avma;
    size_t i = a->at;
    double d = 0;
    GEN z = x;
    if (s.form == ZP_MATRIX) z = gcoeff(x, i % s.rows + 1, i / s.rows + 1);
    else if (s.form == ZP_VECTOR)
      z = typ(x) == t_VECSMALL ? stoi(x[i+1]) : gel(x,i+1);
    a->status = exact_double(z, &d);
    /* INT_MIN is R's NA */
    if (a->status == ZP_OK && a->integers
        && (d != floor(d) || d > INT_MAX || d < -INT_MAX)) a->status = ZP_INEXACT;
    if (a->status != ZP_OK) return;
    if (a->integers) a->integers[i] = (int)d; else a->doubles[i] = d;
    set_avma(av);
  }
}

zp_status
zp_numbers(void *value, double *doubles, int *integers, size_t *at)
{
  numbers_args a;
  zp_status status;
  a.x = value; a.doubles = doubles; a.integers = integers;
  a.at = 0; a.status = ZP_OK;
  status = zp_run(numbers_body, &a);
  *at = a.at;
  return status == ZP_OK ? a.status : status;
}

static void
text_body(void *value) { keep(&result, GENtostr_raw(value_of(value))); }

zp_status
zp_text(void *value, const char **text)
{
  zp_status status = zp_run(text_body, value);
  *text = result ? result : "";
  return status;
}

void
zp_free(void *value)
{
  handle *h = (handle *)value;
  if (!h) return;
  if (active) { h->next = waiting; waiting = h; }
  else release(h);
}

zp_options
zp_get_options(void)
{
  zp_options now = defaults;
  if (started)
  {
    now.stack = pari_mainstack->rsize;
    now.stack_max = pari_mainstack->vsize;
    now.precision = (int)getrealprecision();
  }
  return now;
}

static void
options_body(void *data)
{
  zp_options *wanted = (zp_options *)data, now = zp_get_options();
  if (wanted->precision != now.precision)
  {
    char digits[32];
    snprintf(digits, sizeof(digits), "%d", wanted->precision);
    (void)sd_realprecision(digits, d_SILENT);
  }
  /* If the system has no memory for even the smallest stack, this leaves PARI
   * without one. */
  if (wanted->stack != now.stack || wanted->stack_max != now.stack_max)
    paristack_setsize(wanted->stack, wanted->stack_max);
}

zp_status
zp_set_options(zp_options wanted)
{
  zp_status status = zp_start(wanted.stack, wanted.stack_max);
  return status == ZP_OK ? zp_run(options_body, &wanted) : status;
}

static void
version_body(void *data)
{
  GEN v = pari_version();
  (void)data;
  keep(&result, stack_sprintf("%ld.%ld.%ld",
                              itos(gel(v,1)), itos(gel(v,2)), itos(gel(v,3))));
}

zp_status
zp_version(const char **text)
{
  zp_status status = zp_run(version_body, NULL);
  *text = result ? result : "";
  return status;
}

const char *
zp_error_name(void) { return error_name; }

const char *
zp_error_message(void) { return error_message ? error_message : ""; }

const char *
zp_output(void) { return printed[0].s ? printed[0].s : ""; }

const char *
zp_error_output(void) { return printed[1].s ? printed[1].s : ""; }
