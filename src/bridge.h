/* The one way into PARI.
 *
 * bridge.c includes PARI's headers and no R header; the files that include R's
 * headers include this one and no PARI header. Both see only plain C types
 * here: PARI redefines `long` on Windows x64, so `long` must not appear.
 *
 * It links without R (tools/replay). Nothing here calls back into R, and no
 * PARI jump leaves this interface. */
#ifndef ZUPARI_BRIDGE_H
#define ZUPARI_BRIDGE_H

#include <stddef.h>

typedef enum {
  ZP_OK = 0,
  ZP_ERROR,       /* PARI raised an error: zp_error_name(), zp_error_message() */
  ZP_RESIZED,     /* PARI's stack was resized, which abandons the evaluation */
  ZP_BUSY,        /* called while another entry is running */
  ZP_NOT_STARTED,
  ZP_NO_MEMORY
} zp_status;

/* Start PARI with a stack of `stack` bytes that may grow to `stack_max` (0: no
 * growth). Installs no signal handler. Starting twice is ZP_OK and changes
 * nothing. */
zp_status zp_start(size_t stack, size_t stack_max);

/* Free everything PARI holds. Safe when PARI is not running. */
void zp_stop(void);

/* Every entry goes through this: call body(data) with PARI's errors caught,
 * and give PARI its whole stack back afterwards, whatever happened. `body` may
 * be left by a jump at any PARI call, so it holds no resource of its own, and
 * it copies what must survive off the PARI stack. */
zp_status zp_run(void (*body)(void *), void *data);

/* Evaluate GP source text. *text is the printed value, "" for none. */
zp_status zp_eval(const char *code, const char **text);

/* PARI's version, such as "2.19.1". Asks the running library. */
zp_status zp_version(const char **text);

/* The last error: PARI's name for it, such as "e_INV", and its message. */
const char *zp_error_name(void);
const char *zp_error_message(void);

/* Every string returned above belongs to the bridge and is valid until the
 * next zp_ call. */

#endif
