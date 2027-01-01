/* The one way into PARI.
 *
 * bridge.c includes PARI's headers and no R header; the files that include R's
 * headers include this one and no PARI header. Both see only plain C types
 * here: PARI redefines `long` on Windows x64, so `long` must not appear.
 *
 * It links without R (tools/replay). Nothing here calls back into the host, but
 * for the check that zp_on_poll() sets, and no PARI jump leaves this interface. */
#ifndef ZUPARI_BRIDGE_H
#define ZUPARI_BRIDGE_H

#include <stddef.h>

/* How an interrupt reaches a computation. On Unix SIGINT jumps out of it. On
 * Windows that cannot be done, so PARI looks for one while it computes. The
 * second way also works on Unix, for tests: -DPARI_POLL_INTERRUPTS. */
#if defined(_WIN32) && !defined(PARI_POLL_INTERRUPTS)
#  define PARI_POLL_INTERRUPTS
#endif

typedef enum {
  ZP_OK = 0,
  ZP_ERROR,       /* PARI raised an error: zp_error_name(), zp_error_message() */
  ZP_RESIZED,     /* PARI's stack was resized, which abandons the evaluation */
  ZP_INTERRUPTED, /* the user stopped the computation */
  ZP_BUSY,        /* called while another entry is running */
  ZP_STALE,       /* a handle from before zp_stop() */
  ZP_NOT_STARTED,
  ZP_NO_MEMORY,
  ZP_NO_VALUE,    /* source text given as a value has none, like a loop */
  ZP_INEXACT,     /* the number is not one of the type asked for */
  ZP_NOT_NUMBER,  /* nor is it a number that could be */
  ZP_NO_FUNCTION, /* no function that zp_call() can call: zp_error_message() */
  ZP_BAD_CALL     /* the arguments do not fit the function: the same */
} zp_status;

typedef enum { ZP_SCALAR, ZP_VECTOR, ZP_MATRIX } zp_form;

/* `n` is the number of entries. Those of a matrix are in columns. */
typedef struct {
  zp_form form;
  size_t n, rows, cols;
} zp_shape;

typedef enum {
  ZP_INTEGERS,
  ZP_DOUBLES,  /* finite, and whole unless `digits` is set */
  ZP_DECIMALS, /* text such as "-1.5e3", with `digits` set */
  ZP_SOURCE,   /* GP source text, evaluated in order */
  ZP_LIST,     /* always a vector */
  ZP_HANDLE,   /* always a scalar */
  ZP_MISSING   /* an argument of zp_call() that is left out */
} zp_kind;

/* A value of the caller's, to be made in PARI: a number, a row vector or a
 * matrix. The caller keeps what it points to. */
typedef struct zp_arg {
  zp_kind kind;
  zp_shape shape;
  int digits; /* 0: exact integers; else real numbers of so many digits */
  union {
    const int *integers;
    const double *doubles;
    const char *const *strings;
    const struct zp_arg *items;
    void *handle;
  } of;
} zp_arg;

typedef struct {
  size_t stack;     /* bytes of PARI's stack at the start of an entry */
  size_t stack_max; /* bytes it may grow to; 0: no growth */
  int precision;    /* decimal digits of a real number */
} zp_options;

/* Start PARI with a stack of `stack` bytes that may grow to `stack_max` (0: no
 * growth), or with the defaults if both are 0. Installs no signal handler, and
 * turns PARI's `secure` on. Starting twice is ZP_OK and changes nothing. */
zp_status zp_start(size_t stack, size_t stack_max);

/* Free everything PARI holds. A handle then holds no value: it is ZP_STALE, also
 * after a new start, and is still given to zp_free(). Safe when PARI is not
 * running. 0: an entry is running, and nothing was done. */
int zp_stop(void);

/* A handle that is not stale. */
int zp_is_live(void *value);

/* Where PARI_POLL_INTERRUPTS is set: a function that says whether the user wants
 * to stop. It is called about ten times a second, in the thread of the entry,
 * while PARI is computing. It must return, and not by a jump. What it calls here
 * is refused with ZP_BUSY, but for zp_free(), which waits. Elsewhere it is never
 * called. */
void zp_on_poll(int (*wants_to_stop)(void));

/* The options in force, or the defaults before the start. PARI rounds
 * stack_max up to whole pages, and lowers it when the system refuses. */
zp_options zp_get_options(void);

/* Change them, or start with them. Every handle stays valid. */
zp_status zp_set_options(zp_options wanted);

/* Bytes of C stack that the caller has left, for the next entry only. PARI
 * raises an error before it has used them. Without this, or with 0, PARI
 * assumes that the whole of the system's limit is there. */
void zp_c_stack(size_t room);

/* Every entry goes through this: call body(data) with PARI's errors caught,
 * and give PARI its whole stack back afterwards, whatever happened. `body` may
 * be left by a jump at any point, so it holds no resource of its own, and it
 * copies what must survive off the PARI stack. SIGINT belongs to this function
 * while it runs, and to the host again when it returns. An interrupt that came
 * in between is always ZP_INTERRUPTED, even if it came too late to save work. */
zp_status zp_run(void (*body)(void *), void *data);

/* Evaluate GP source text. *value becomes a handle: a copy on the heap, which
 * the caller owns and gives to zp_free(). NULL after an error, and for source
 * text that has no value. */
zp_status zp_eval(const char *code, void **value);

/* Make a handle for x. */
zp_status zp_value(const zp_arg *x, void **value);

/* Apply a GP operator or function to n values, 1 or 2 of them: + - * / ^ % and
 * \ (GP's names), abs, floor, ceil, truncate, sign. *value becomes a handle.
 * A comparison, == != < <= > >=, sets *answer to 0 or 1 and *value to NULL. */
zp_status zp_operate(const char *op, const zp_arg *x, int n, void **value,
                     int *answer);

/* Call a GP function by name: one of PARI's, one that GP source text defined, or
 * a member function, whose name here is "_.disc" for GP's x.disc. PARI's table of
 * functions decides which arguments there are. *value becomes a handle, or NULL
 * if the function gives no value. */
zp_status zp_call(const char *name, const zp_arg *x, int n, void **value);

/* PARI's table of functions: the name and the argument codes of each, or NULL
 * for a code if GP's compiler knows the function itself. Fills in n of them at
 * most and returns how many there are. Not an entry. */
size_t zp_functions(const char **names, const char **codes, size_t n);

/* The shape of a live handle's value. A list of GP is a vector here, and what is
 * neither vector nor matrix is a scalar. Not an entry: it runs no PARI code. */
zp_shape zp_shape_of(void *value);

/* Make a handle for each entry of a vector, each column of a matrix, or the
 * scalar itself, into items[0..n-1]. After an error they are all NULL. */
zp_status zp_elements(void *value, void **items, size_t n);

/* The entries as numbers, each exactly equal to PARI's, into `doubles` or into
 * `integers`, whichever is not NULL. They have room for zp_shape_of(value).n.
 * ZP_INEXACT and ZP_NOT_NUMBER say which entry it was in *at, from 0. */
zp_status zp_numbers(void *value, double *doubles, int *integers, size_t *at);

/* The value as GP source text, in full. */
zp_status zp_text(void *value, const char **text);

/* Free a handle, at any time. Keeps the strings below valid. */
void zp_free(void *value);

/* The PARI value of a live handle, for the drivers in tools/. */
void *zp_pari_value(void *value);

/* PARI's version, such as "2.19.1". Asks the running library. */
zp_status zp_version(const char **text);

/* The last error: PARI's name for it, such as "e_INV", and its message. */
const char *zp_error_name(void);
const char *zp_error_message(void);

/* What the last entry printed: to its output, and to its error stream. */
const char *zp_output(void);
const char *zp_error_output(void);

/* Every string returned above belongs to the bridge and is valid until the
 * next entry: zp_start(), zp_set_options() or a function that calls zp_run(). */

#endif
