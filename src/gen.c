/* The .Call routines. R's headers and no PARI header: see bridge.h.
 *
 * No R function is called between the start of an entry into PARI and its end.
 * What R must allocate for a result is allocated before the entry. */
#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>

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
    case ZP_BUSY:
        set_error(reply, "zupari_busy_error", "PARI is running already");
        break;
    default:
        set_error(reply, "zupari_e_MEM_error", "not enough memory for PARI");
    }
    print_output();
}

/* Cstack_info() of the caller: its size and how much is in use. NA is
 * unknown. A frame or two more are in use here, which bridge.c has margin
 * for. */
static void set_c_stack(SEXP info)
{
    const int *x = INTEGER(info);
    if (x[0] == NA_INTEGER || x[1] == NA_INTEGER) zp_c_stack(0);
    else zp_c_stack(x[0] > x[1] ? (size_t)(x[0] - x[1]) : 1);
}

static void finalize(SEXP handle)
{
    void *value = R_ExternalPtrAddr(handle);
    R_ClearExternalPtr(handle);
    zp_free(value);
}

static SEXP handle_tag(void)
{
    return Rf_install("zupari_gen");
}

/* A handle that is owned before there is anything to own. */
static SEXP new_handle(void)
{
    SEXP class, handle = PROTECT(
        R_MakeExternalPtr(NULL, handle_tag(), R_NilValue));
    R_RegisterCFinalizerEx(handle, finalize, TRUE);
    class = PROTECT(Rf_mkString("zupari_gen"));
    Rf_setAttrib(handle, R_ClassSymbol, class);
    UNPROTECT(2);
    return handle;
}

SEXP zupari_eval(SEXP text, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    SEXP handle = PROTECT(new_handle());
    const char *code = CHAR(STRING_ELT(text, 0));
    void *value = NULL;
    zp_status status = zp_start(0, 0);

    if (status == ZP_OK) {
        set_c_stack(c_stack);
        status = zp_eval(code, &value);
    }
    if (value) {
        R_SetExternalPtrAddr(handle, value);
        SET_VECTOR_ELT(reply, 0, handle);
    }
    finish(reply, status);
    UNPROTECT(2);
    return reply;
}

SEXP zupari_text(SEXP handle, SEXP c_stack)
{
    SEXP reply = PROTECT(Rf_allocVector(VECSXP, 2));
    void *value = NULL;

    if (TYPEOF(handle) == EXTPTRSXP && R_ExternalPtrTag(handle) == handle_tag())
        value = R_ExternalPtrAddr(handle);
    if (!value) {
        set_error(reply, "zupari_handle_error",
                  "this handle holds no PARI value: it is not one that pari() "
                  "made in this session");
    } else {
        const char *s;
        zp_status status;
        set_c_stack(c_stack);
        status = zp_text(value, &s);
        if (status == ZP_OK) SET_VECTOR_ELT(reply, 0, utf8(s));
        finish(reply, status);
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
