/* See bridge.h. This file includes PARI's headers and no R header. */
#include "bridge.h"

#include "pari.h"
#include "paripriv.h"

static int started = 0;
static int active = 0; /* an entry is running, and `env` is its jump target */
static sigjmp_buf env;

static char *result = NULL; /* malloc'ed; owned here until the next entry */
static int no_memory = 0;
static char error_name[32];
static char *error_message = NULL;
static int in_handler = 0;

static void
keep(char **slot, const char *s)
{
  size_t n = strlen(s) + 1;
  free(*slot);
  *slot = (char *)malloc(n);
  if (*slot) memcpy(*slot, s, n);
  else no_memory = 1;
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
  s = pari_err2str(e);
  keep(&error_message, s);
  pari_free(s);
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
  free(result); result = NULL;
  free(error_message); error_message = NULL;
  error_name[0] = 0;
  no_memory = in_handler = 0;
}

zp_status
zp_start(size_t stack, size_t stack_max)
{
  if (started) return ZP_OK;
  clear();
  /* Set first: pari_init_opts() can already raise an error. */
  cb_pari_err_recover = on_recover;
  if (sigsetjmp(env, 0)) return ZP_NO_MEMORY;
  /* Neither INIT_SIGm nor INIT_JMPm: signals and recovery are not PARI's. */
  pari_init_opts(stack, 0, INIT_DFTm);
  if (stack_max) paristack_setsize(stack, stack_max);
  cb_pari_err_handle = on_error;
  GP_DATA->breakloop = 0;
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
  active = 1;
  clear();
  /* PARI refuses to recurse past a limit measured from here. */
#ifdef __GNUC__
  pari_stackcheck_init(__builtin_frame_address(0));
#else
  pari_stackcheck_init(&jumped);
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
    parivstack_reset();
  }
  else
  { /* the cleanup itself failed: the stack could not be given back */
    status = ZP_ERROR;
    set_avma(pari_mainstack->top);
  }
  active = 0;
  return no_memory ? ZP_NO_MEMORY : status;
}

static void
eval_body(void *data)
{
  GEN z = gp_read_str_multiline((const char *)data, NULL);
  if (z == gnil) keep(&result, "");
  else keep(&result, GENtostr_unquoted(simplify_shallow(z)));
}

zp_status
zp_eval(const char *code, const char **text)
{
  zp_status status = zp_run(eval_body, (void *)code);
  *text = result ? result : "";
  return status;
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
