#define R_NO_REMAP
#include <R.h>
#include <Rinternals.h>
#include <R_ext/Rdynload.h>
#include <R_ext/Visibility.h>

#include "bridge.h"
#include "zupari.h"

static const R_CallMethodDef call_methods[] = {
    {"zupari_call", (DL_FUNC) &zupari_call, 3},
    {"zupari_check", (DL_FUNC) &zupari_check, 1},
    {"zupari_functions", (DL_FUNC) &zupari_functions, 0},
    {"zupari_eval", (DL_FUNC) &zupari_eval, 2},
    {"zupari_elements", (DL_FUNC) &zupari_elements, 2},
    {"zupari_numbers", (DL_FUNC) &zupari_numbers, 3},
    {"zupari_interrupt", (DL_FUNC) &zupari_interrupt, 0},
    {"zupari_operate", (DL_FUNC) &zupari_operate, 3},
    {"zupari_options", (DL_FUNC) &zupari_options, 1},
    {"zupari_stop", (DL_FUNC) &zupari_stop, 0},
    {"zupari_text", (DL_FUNC) &zupari_text, 2},
    {"zupari_value", (DL_FUNC) &zupari_value, 3},
    {"zupari_version", (DL_FUNC) &zupari_version, 0},
    {NULL, NULL, 0}
};

void attribute_visible R_init_zupari(DllInfo *dll)
{
    R_registerRoutines(dll, NULL, call_methods, NULL, NULL);
    R_useDynamicSymbols(dll, FALSE);
    R_forceSymbols(dll, TRUE);
    zupari_init_interrupts();
}

void attribute_visible R_unload_zupari(DllInfo *dll)
{
    (void) dll;
    (void) zupari_release_all();
}
