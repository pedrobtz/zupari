/* See bridge.h. This file includes PARI's headers and no R header. */
#include "bridge.h"

#include "pari.h"
#include "paripriv.h"

extern THREAD void *PARI_stack_limit; /* language/anal.h */

/* Address space for stack_max is reserved, not used, and 1 GB of it is there
 * on every machine R runs on. */
static const zp_options defaults = { 8000000, 1000000000, 38 };

static int started = 0;
static int active = 0; /* an entry is running, and `env` is its jump target */
static sigjmp_buf env;

static char *result = NULL; /* malloc'ed; owned here until the next entry */
static int no_memory = 0;
static char error_name[32];
static char *error_message = NULL;
static int in_handler = 0;
static size_t c_stack = 0; /* for the next entry; 0: not known */

static struct { char *s; size_t used, size; } printed[2];

/* PARI prints. Called with PARI frames live, so the text waits here. */
static void
on_output(int err, const char *s, size_t n)
{
  size_t need = printed[err].used + n + 1;
  if (need > printed[err].size)
  {
    size_t size = 2 * need;
    char *t = (char *)realloc(printed[err].s, size);
    if (!t) { no_memory = 1; return; }
    printed[err].s = t; printed[err].size = size;
  }
  memcpy(printed[err].s + printed[err].used, s, n);
  printed[err].used += n;
  printed[err].s[printed[err].used] = 0;
}

static void
keep(char **slot, const char *s)
{
  size_t n = strlen(s) + 1;
  free(*slot);
  *slot = (char *)malloc(n);
  if (*slot) memcpy(*slot, s, n);
  else no_memory = 1;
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
  t = (char *)malloc(m + n + 16);
  if (!t) { no_memory = 1; return; }
  snprintf(t, m + n + 16, "%s, at \"%.*s\"", error_message, (int)n, at);
  free(error_message); error_message = t;
}

/* PARI calls this when an error is raised and no iferr() catches it, before it
 * unwinds. Formatting can raise another error, which comes back here. */
static int
on_error(GEN e)
{
  char *s;
  if (in_handler) return 0;
  in_handler = 1;
  snprintf(error_name, sizeof(error_name), "%s", numerr_name(err_get_num(e)));
  if (err_get_num(e) == e_STACK)
  { /* PARI's own message tells the user to change a GP default */
    char buf[160];
    size_t limit = pari_mainstack->vsize? pari_mainstack->vsize
                                        : pari_mainstack->rsize;
    snprintf(buf, sizeof(buf), "the PARI stack overflows: its limit is %llu "
             "bytes, and pari_options(stack_max = ) raises it",
             (unsigned long long)limit);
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
on_recover(long numerr) { siglongjmp(env, numerr < 0 ? -1 : 1); }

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
  GP_DATA->breakloop = 0;
  GP_DATA->secure = 1;
  DEBUGMEM = 0; /* or each growth of the stack is a warning */
  started = 1;
  return ZP_OK;
}

void
zp_stop(void)
{
  clear();
  if (!started || active) return;
  started = 0;
  /* pari_close() would reset R's signal handlers. */
  if (!sigsetjmp(env, 0)) pari_close_opts(INIT_DFTm);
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
  jumped = sigsetjmp(env, 0);
  if (phase == 0)
  {
    phase = 1;
    body(data);
  }
  else if (phase == 1) status = jumped < 0 ? ZP_RESIZED : ZP_ERROR;
  if (phase == 1)
  {
    phase = 2;
    if (status == ZP_ERROR) gp_context_restore(&saved);
    else if (status == ZP_RESIZED) tmp_restore(saved.file.file);
    pari_buffers_release(buffers);
    set_avma(pari_mainstack->top);
    if (pari_mainstack->top) parivstack_reset();
  }
  else
  { /* the cleanup itself failed: the stack could not be given back */
    status = ZP_ERROR;
    set_avma(pari_mainstack->top);
  }
  active = 0;
  if (status == ZP_ERROR && !error_name[0])
  { /* PARI left without an error, as breakpoint() does */
    snprintf(error_name, sizeof(error_name), "e_MISC");
    keep(&error_message, "the evaluation was abandoned");
  }
  return no_memory ? ZP_NO_MEMORY : status;
}

typedef struct { const char *code; void *value; } eval_args;

static void
eval_body(void *data)
{
  eval_args *a = (eval_args *)data;
  GEN z = gp_read_str_multiline(a->code, NULL);
  if (z != gnil) a->value = gclone(simplify_shallow(z));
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

static void
text_body(void *value) { keep(&result, GENtostr_raw((GEN)value)); }

zp_status
zp_text(void *value, const char **text)
{
  zp_status status = zp_run(text_body, value);
  *text = result ? result : "";
  return status;
}

void
zp_free(void *value) { if (value && started) gunclone_deep((GEN)value); }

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
