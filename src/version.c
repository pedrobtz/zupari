#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>

#include "bridge.h"
#include "zupari.h"

/* PARI starts on first use. Stage 2 makes both sizes options. */
#define STACK_BYTES ((size_t)8000000)

SEXP zupari_version(void)
{
    const char *text = "";
    zp_status status = zp_start(STACK_BYTES, 0);
    if (status == ZP_OK) status = zp_version(&text);
    if (status != ZP_OK)
        Rf_error("PARI could not start (status %d): %s", (int)status,
                 zp_error_message());
    return Rf_mkString(text);
}
