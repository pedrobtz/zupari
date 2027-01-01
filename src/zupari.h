#ifndef ZUPARI_H
#define ZUPARI_H

#include <Rinternals.h>

/* Every routine returns list(value, error). `error` is NULL, or a class and a
 * message for which the R code raises the condition. */
SEXP zupari_eval(SEXP text, SEXP c_stack);
SEXP zupari_text(SEXP handle, SEXP c_stack);
SEXP zupari_version(void);

/* `x` is an R value that R/convert.R has checked. `digits` is 0 for exact
 * integers and GP source text, or the digits of real numbers. */
SEXP zupari_value(SEXP x, SEXP digits, SEXP c_stack);

/* `args` is a list of one or two such values. The value is a handle, or TRUE or
 * FALSE for a comparison. */
SEXP zupari_operate(SEXP op, SEXP args, SEXP c_stack);

/* Call a GP function. `args` is a list of such values, and of NULL for an argument
 * that is left out. The value is NULL if the function gives none. */
SEXP zupari_call(SEXP name, SEXP args, SEXP c_stack);

/* PARI's table of functions: list(names, argument codes). For the tests. */
SEXP zupari_functions(void);

/* A list of handles; and the numbers of a handle, as integers or doubles. */
SEXP zupari_elements(SEXP handle, SEXP c_stack);
SEXP zupari_numbers(SEXP handle, SEXP as_integer, SEXP c_stack);

/* `wanted` is c(stack, stack_max, precision), or NULL to read them only. */
SEXP zupari_options(SEXP wanted);

#endif
