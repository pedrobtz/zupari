/* The .Call routines. R's headers and no PARI header: see bridge.h.
 *
 * No R function is called between the start of an entry into PARI and its end,
 * but for wants_to_stop(). What R must allocate for a result is allocated before
 * the entry. */
#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>

#include <signal.h>
#include <stdlib.h>

#include "bridge.h"
#include "zupari.h"

static SEXP utf8(const char *s)
{
    return Rf_ScalarString(Rf_mkCharCE(s, CE_UTF8));
}

/* What PARI printed, in the encoding of R's console. Printing can jump. */
static void print_output(void)
{
    const char *out = zp_output(), *err = zp_error_output();
    if (*out) Rprintf("%s", Rf_translateChar(Rf_mkCharCE(out, CE_UTF8)));
    if (*err) REprintf("%s", Rf_translateChar(Rf_mkCharCE(err, CE_UTF8)));
}

static void set_error(SEXP reply, const char *class, const char *message)
{
    SEXP error = Rf_allocVector(STRSXP, 2);
    SET_VECTOR_ELT(reply, 1, error);
    SET_STRING_ELT(error, 0, Rf_mkChar(class));
    SET_STRING_ELT(error, 1, Rf_mkCharCE(message, CE_UTF8));
}

/****************************** handles ***********************************/

/* What the external pointer of a handle points to. The list has one for every
 * handle whose finalizer has not run. */
typedef struct owner {
    void *value; /* the bridge's, or NULL */
    SEXP weak;   /* the weak reference that carries the finalizer */
    struct owner *prev, *next;
} owner;
static owner *owners = NULL;

static void finalize(SEXP handle)
{
    owner *o = (owner *) R_ExternalPtrAddr(handle);
    R_ClearExternalPtr(handle);
    if (!o) return;
    if (o->prev) o->prev->next = o->next;
    else owners = o->next;
    if (o->next) o->next->prev = o->prev;
    zp_free(o->value);
    free(o);
}

/* Empty every handle and stop PARI. Afterwards R has no finalizer of ours left to
 * run, so the code of this library can go. 0: PARI is running, and nothing was
 * done. */
int zupari_release_all(void)
{
    if (!zp_stop()) return 0;
    while (owners) R_RunWeakRefFinalizer(owners->weak);
    return 1;
}

SEXP zupari_stop(void)
{
    return Rf_ScalarLogical(zupari_release_all());
}

static SEXP handle_tag(void)
{
    return Rf_install("zupari_gen");
}

/* A handle that is owned before there is anything to own. The weak reference does
 * what R_RegisterCFinalizerEx() does, and can also be run early. */
static SEXP new_handle(void)
{
    SEXP class, weak, handle = PROTECT(
        R_MakeExternalPtr(NULL, handle_tag(), R_NilValue));
    owner *o;
    weak = R_MakeWeakRefC(handle, R_NilValue, finalize, TRUE);
    R_SetExternalPtrProtected(handle, weak);
    o = (owner *) malloc(sizeof(*o));
    if (!o) {
        R_RunWeakRefFinalizer(weak);
        Rf_error("cannot allocate memory for a handle");
    }
    o->value = NULL;
    o->weak = weak;
    o->prev = NULL;
    o->next = owners;
    if (owners) owners->prev = o;
    owners = o;
    R_SetExternalPtrAddr(handle, o);
    class = PROTECT(Rf_mkString("zupari_gen"));
    Rf_setAttrib(handle, R_ClassSymbol, class);
    UNPROTECT(2);
    return handle;
}

static void set_value(SEXP handle, void *value)
{
    ((owner *) R_ExternalPtrAddr(handle))->value = value;
}

/* The value of a handle, or NULL if it has none that can be used: one that R has
 * loaded from a file has no address, and a stop of PARI empties them all. */
static void *handle_value(SEXP handle)
{
    void *value = NULL;
    if (TYPEOF(handle) == EXTPTRSXP && R_ExternalPtrTag(handle) == handle_tag()
        && R_ExternalPtrAddr(handle))
        value = ((owner *) R_ExternalPtrAddr(handle))->value;
    return zp_is_live(value) ? value : NULL;
}

static void set_handle_error(SEXP reply)
{
    set_error(reply, "zupari_handle_error",
              "this handle holds no PARI value. Values are lost by saveRDS(), in a "
              "saved workspace and when zupari is unloaded: convert them first, "
              "as as.character() does");
}

/*************************** interrupts ***********************************/

#ifdef PARI_POLL_INTERRUPTS
/* R alone knows how its front end reports an interrupt on Windows, so the user's
 * wish is found out by R's own check, and what it raises is kept here until the
 * computation is over: an interrupt, or the error of setTimeLimit(). */
static SEXP kept = NULL; /* a cell R holds for good; NULL before the first use */

static SEXP check(void *none)
{
    (void) none;
    R_CheckUserInterrupt();
    return R_NilValue;
}

static SEXP keep_condition(SEXP condition, void *stop)
{
    *(int *) stop = 1;
    SETCAR(kept, condition);
    return R_NilValue;
}

static void check_and_keep(void *stop)
{
    SEXP classes = PROTECT(Rf_allocVector(STRSXP, 2));
    SET_STRING_ELT(classes, 0, Rf_mkChar("interrupt"));
    SET_STRING_ELT(classes, 1, Rf_mkChar("error"));
    R_tryCatch(check, NULL, classes, keep_condition, stop, NULL, NULL);
    UNPROTECT(1);
}

/* The one call of R while PARI frames are live. R_ToplevelExec() lets no jump
 * out of it, so PARI's frames stay as they are. */
static int wants_to_stop(void)
{
    int stop = 0;
    return !R_ToplevelExec(check_and_keep, &stop) || stop;
}
#endif

void zupari_init_interrupts(void)
{
#ifdef PARI_POLL_INTERRUPTS
    if (!kept) {
        kept = Rf_cons(R_NilValue, R_NilValue);
        R_PreserveObject(kept);
    }
    zp_on_poll(wants_to_stop);
#endif
}

/* After a computation that was interrupted. Where the signal came to PARI, send
 * it again, to R this time: what follows is R's own interrupt, and this does not
 * return, unless R has interrupts suspended or a handler resumes. Where R was
 * asked, return what it raised. */
SEXP zupari_interrupt(void)
{
#ifdef PARI_POLL_INTERRUPTS
    SEXP condition = PROTECT(CAR(kept));
    SETCAR(kept, R_NilValue);
    UNPROTECT(1);
    return condition;
#else
    raise(SIGINT);
    R_CheckUserInterrupt();
    return R_NilValue;
#endif
}

/* Report how an entry ended, before anything else enters PARI. */
static void finish(SEXP reply, zp_status status)
{
    char class[64];
    switch (status) {
    case ZP_OK:
        break;
    case ZP_ERROR:
        snprintf(class, sizeof(class), "zupari_%s_error", zp_error_name());
        set_error(reply, class, zp_error_message());
        break;
    case ZP_RESIZED:
        set_error(reply, "zupari_resized_error",
                  "the PARI stack was resized, and PARI abandons the code that "
                  "does it: use pari_options() instead");
        break;
    case ZP_INTERRUPTED: /* R/errors.R raises the interrupt */
        set_error(reply, "zupari_interrupt_error",
                  "the computation was interrupted, and its result is lost");
        break;
    case ZP_BUSY: /* what is printed so far is the running entry's */
        set_error(reply, "zupari_busy_error", "PARI is running already");
        return;
    case ZP_STALE:
        set_handle_error(reply);
        break;
    case ZP_NO_VALUE:
        set_error(reply, "zupari_argument_error",
                  "text that is used as a value must have one, and a loop or an "
                  "empty text has none");
        break;
    case ZP_NO_FUNCTION:
        set_error(reply, "zupari_function_error", zp_error_message());
        break;
    case ZP_BAD_CALL:
        set_error(reply, "zupari_argument_error", zp_error_message());
        break;
    default:
        set_error(reply, "zupari_e_MEM_error", "not enough memory for PARI");
    }
    print_output();
}

/* Called right before an entry. An interrupt that R has noted and not acted upon
 * yet would wait for the end of the computation, so it is raised now.
 *
 * `info` is Cstack_info() of the caller: its size and how much is in use. NA is
 * unknown. A frame or two more are in use here, which bridge.c has margin
 * for. */
static void prepare(SEXP info)
{
    const int *x = INTEGER(info);
    R_CheckUserInterrupt();
    if (x[0] == NA_INTEGER || x[1] == NA_INTEGER) zp_c_stack(0);
    else zp_c_stack(x[0] > x[1] ? (size_t)(x[0] - x[1]) : 1);
}

SEXP zupari_eval(SEXP text, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    SEXP handle = PROTECT(new_handle());
    const char *code = CHAR(STRING_ELT(text, 0));
    void *value = NULL;
    zp_status status = zp_start(0, 0);

    if (status == ZP_OK) {
        prepare(c_stack);
        status = zp_eval(code, &value);
    }
    if (value) {
        set_value(handle, value);
        SET_VECTOR_ELT(reply, 0, handle);
    }
    finish(reply, status);
    UNPROTECT(2);
    return reply;
}

/* The handle itself, for what uses no value of it: as.pari(x) and +x. */
SEXP zupari_check(SEXP handle)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    if (handle_value(handle)) SET_VECTOR_ELT(reply, 0, handle);
    else set_handle_error(reply);
    UNPROTECT(1);
    return reply;
}

SEXP zupari_text(SEXP handle, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    void *value = handle_value(handle);

    if (!value) {
        set_handle_error(reply);
    } else {
        const char *s;
        zp_status status;
        prepare(c_stack);
        status = zp_text(value, &s);
        if (status == ZP_OK) SET_VECTOR_ELT(reply, 0, utf8(s));
        finish(reply, status);
    }
    UNPROTECT(1);
    return reply;
}

static const char **strings(SEXP x)
{
    R_xlen_t i, n = XLENGTH(x);
    const char **s = (const char **) R_alloc((size_t) n, sizeof(*s));
    for (i = 0; i < n; i++) s[i] = CHAR(STRING_ELT(x, i));
    return s;
}

/* Describe an R value for the bridge. R/convert.R has checked it: no NA, no
 * fraction unless `digits` is set, text in UTF-8, and no other type. What is
 * allocated here goes when .Call returns. 0: a handle that holds nothing. */
static int describe(SEXP x, int digits, zp_arg *arg)
{
    SEXP dim = Rf_getAttrib(x, R_DimSymbol);
    R_xlen_t i, n = Rf_xlength(x);

    R_CheckStack();
    arg->digits = digits;
    arg->shape.n = arg->shape.rows = (size_t) n;
    arg->shape.cols = 1;
    arg->shape.form = n == 1 ? ZP_SCALAR : ZP_VECTOR;
    if (TYPEOF(dim) == INTSXP && LENGTH(dim) == 2) {
        arg->shape.form = ZP_MATRIX;
        arg->shape.rows = (size_t) INTEGER(dim)[0];
        arg->shape.cols = (size_t) INTEGER(dim)[1];
    }
    switch (TYPEOF(x)) {
    case INTSXP:
        arg->kind = ZP_INTEGERS;
        arg->of.integers = INTEGER(x);
        break;
    case REALSXP:
        arg->kind = ZP_DOUBLES;
        arg->of.doubles = REAL(x);
        break;
    case STRSXP:
        arg->kind = digits ? ZP_DECIMALS : ZP_SOURCE;
        arg->of.strings = strings(x);
        break;
    case VECSXP: {
        zp_arg *items = (zp_arg *) R_alloc((size_t) n, sizeof(*items));
        arg->kind = ZP_LIST;
        arg->shape.form = ZP_VECTOR;
        for (i = 0; i < n; i++)
            if (!describe(VECTOR_ELT(x, i), digits, items + i)) return 0;
        arg->of.items = items;
        break;
    }
    default:
        arg->kind = ZP_HANDLE;
        arg->shape.form = ZP_SCALAR;
        arg->of.handle = handle_value(x);
        return arg->of.handle != NULL;
    }
    return 1;
}

SEXP zupari_value(SEXP x, SEXP digits, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    SEXP handle = PROTECT(new_handle());
    void *value = NULL;
    zp_arg arg;

    if (!describe(x, Rf_asInteger(digits), &arg)) {
        set_handle_error(reply);
    } else {
        zp_status status = zp_start(0, 0);
        if (status == ZP_OK) {
            prepare(c_stack);
            status = zp_value(&arg, &value);
        }
        if (value) {
            set_value(handle, value);
            SET_VECTOR_ELT(reply, 0, handle);
        }
        finish(reply, status);
    }
    UNPROTECT(2);
    return reply;
}

SEXP zupari_operate(SEXP op, SEXP args, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    SEXP handle = PROTECT(new_handle());
    int i, good = 1, answer = 0, n = LENGTH(args) == 2 ? 2 : 1;
    void *value = NULL;
    zp_arg arg[2];

    for (i = 0; i < n && good; i++)
        good = describe(VECTOR_ELT(args, i), 0, arg + i);
    if (!good) {
        set_handle_error(reply);
    } else {
        zp_status status = zp_start(0, 0);
        if (status == ZP_OK) {
            prepare(c_stack);
            status = zp_operate(CHAR(STRING_ELT(op, 0)), arg, n, &value,
                                &answer);
        }
        if (value) {
            set_value(handle, value);
            SET_VECTOR_ELT(reply, 0, handle);
        } else if (status == ZP_OK) {
            SET_VECTOR_ELT(reply, 0, Rf_ScalarLogical(answer));
        }
        finish(reply, status);
    }
    UNPROTECT(2);
    return reply;
}

SEXP zupari_call(SEXP name, SEXP args, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    SEXP handle = PROTECT(new_handle());
    int i, good = 1, n = LENGTH(args);
    void *value = NULL;
    zp_arg *arg = (zp_arg *) R_alloc((size_t) n, sizeof(*arg));

    for (i = 0; i < n && good; i++) {
        SEXP x = VECTOR_ELT(args, i);
        if (x == R_NilValue) arg[i].kind = ZP_MISSING;
        else good = describe(x, 0, arg + i);
    }
    if (!good) {
        set_handle_error(reply);
    } else {
        zp_status status = zp_start(0, 0);
        if (status == ZP_OK) {
            prepare(c_stack);
            status = zp_call(CHAR(STRING_ELT(name, 0)), arg, n, &value);
        }
        if (value) {
            set_value(handle, value);
            SET_VECTOR_ELT(reply, 0, handle);
        }
        finish(reply, status);
    }
    UNPROTECT(2);
    return reply;
}

SEXP zupari_functions(void)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2)), value, names, codes;
    zp_status status = zp_start(0, 0);
    size_t i, n = zp_functions(NULL, NULL, 0);
    const char **name = (const char **) R_alloc(n, sizeof(*name));
    const char **code = (const char **) R_alloc(n, sizeof(*code));

    zp_functions(name, code, n);
    value = Rf_allocVector(VECSXP, 2);
    SET_VECTOR_ELT(reply, 0, value);
    names = Rf_allocVector(STRSXP, (R_xlen_t) n);
    SET_VECTOR_ELT(value, 0, names);
    codes = Rf_allocVector(STRSXP, (R_xlen_t) n);
    SET_VECTOR_ELT(value, 1, codes);
    for (i = 0; i < n; i++) {
        SET_STRING_ELT(names, (R_xlen_t) i, Rf_mkChar(name[i]));
        SET_STRING_ELT(codes, (R_xlen_t) i,
                       code[i] ? Rf_mkChar(code[i]) : NA_STRING);
    }
    finish(reply, status);
    UNPROTECT(1);
    return reply;
}

SEXP zupari_elements(SEXP handle, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    void *value = handle_value(handle);

    if (!value) {
        set_handle_error(reply);
    } else {
        zp_shape shape = zp_shape_of(value);
        size_t i, n = shape.form == ZP_MATRIX ? shape.cols : shape.n;
        SEXP list = PROTECT(Rf_allocVector(VECSXP, (R_xlen_t) n));
        void **items = (void **) R_alloc(n, sizeof(*items));
        zp_status status;
        for (i = 0; i < n; i++)
            SET_VECTOR_ELT(list, (R_xlen_t) i, new_handle());
        prepare(c_stack);
        status = zp_elements(value, items, n);
        for (i = 0; i < n; i++)
            set_value(VECTOR_ELT(list, (R_xlen_t) i), items[i]);
        if (status == ZP_OK) SET_VECTOR_ELT(reply, 0, list);
        finish(reply, status);
        UNPROTECT(1);
    }
    UNPROTECT(1);
    return reply;
}

/* Say which entry of a value is no number of the R type, and of which kind. */
static void set_number_error(SEXP reply, zp_status status, zp_shape shape,
                             size_t at, const char *type)
{
    char which[64] = "the value", message[200];
    if (shape.form != ZP_SCALAR)
        snprintf(which, sizeof(which), "entry %.0f", (double) at + 1);
    if (status == ZP_INEXACT) {
        snprintf(message, sizeof(message), "%s is not exactly equal to any %s: "
                 "as.character() gives it in full", which, type);
        set_error(reply, "zupari_inexact_error", message);
    } else {
        snprintf(message, sizeof(message), "%s is not an integer, a rational or "
                 "a real number: as.character() gives it as text", which);
        set_error(reply, "zupari_type_error", message);
    }
}

SEXP zupari_numbers(SEXP handle, SEXP as_integer, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    void *value = handle_value(handle);

    if (!value) {
        set_handle_error(reply);
    } else {
        int integer = LOGICAL(as_integer)[0];
        SEXPTYPE type = integer ? INTSXP : REALSXP;
        zp_shape shape = zp_shape_of(value);
        size_t at;
        zp_status status;
        SEXP x = PROTECT(
            shape.form == ZP_MATRIX
                ? Rf_allocMatrix(type, (int) shape.rows, (int) shape.cols)
                : Rf_allocVector(type, (R_xlen_t) shape.n));
        prepare(c_stack);
        status = integer ? zp_numbers(value, NULL, INTEGER(x), &at)
                         : zp_numbers(value, REAL(x), NULL, &at);
        if (status == ZP_OK) SET_VECTOR_ELT(reply, 0, x);
        if (status == ZP_INEXACT || status == ZP_NOT_NUMBER)
            set_number_error(reply, status, shape, at,
                             integer ? "R integer" : "double");
        else
            finish(reply, status);
        UNPROTECT(1);
    }
    UNPROTECT(1);
    return reply;
}

SEXP zupari_options(SEXP wanted)
{
    SEXP values, reply = PROTECT(Rf_allocVector(VECSXP, 2));
    zp_options now;

    if (wanted != R_NilValue) {
        const double *x = REAL(wanted);
        now.stack = (size_t)x[0];
        now.stack_max = (size_t)x[1];
        now.precision = (int)x[2];
        finish(reply, zp_set_options(now));
    }
    now = zp_get_options();
    values = Rf_allocVector(REALSXP, 3);
    SET_VECTOR_ELT(reply, 0, values);
    REAL(values)[0] = (double)now.stack;
    REAL(values)[1] = (double)(now.stack_max ? now.stack_max : now.stack);
    REAL(values)[2] = now.precision;
    UNPROTECT(1);
    return reply;
}

SEXP zupari_version(void)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    const char *s;
    zp_status status = zp_start(0, 0);
    if (status == ZP_OK) status = zp_version(&s);
    if (status == ZP_OK) SET_VECTOR_ELT(reply, 0, utf8(s));
    finish(reply, status);
    UNPROTECT(1);
    return reply;
}
