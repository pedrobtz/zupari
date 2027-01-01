#ifndef ZUPARI_H
#define ZUPARI_H

#include <Rinternals.h>

/* Every routine returns list(value, error). `error` is NULL, or a class and a
 * message for which the R code raises the condition. */
SEXP zupari_eval(SEXP text, SEXP c_stack);
SEXP zupari_text(SEXP handle, SEXP c_stack);
SEXP zupari_version(void);

/* `wanted` is c(stack, stack_max, precision), or NULL to read them only. */
SEXP zupari_options(SEXP wanted);

#endif
