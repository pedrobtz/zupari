#' Evaluate a GP expression
#'
#' Evaluates an expression written in GP, PARI's own language, and returns a
#' handle to its value. The value stays in PARI.
#'
#' Use it for GP code. [as.pari()] converts an R value, and the functions such as
#' [pari_factor()] and [pari_call()] take R values and text as they are.
#'
#' @details
#' PARI starts on first use. One PARI runs for the whole R session, so a
#' variable or a function that one expression defines is there for the next.
#'
#' The text may have several lines. Statements are separated by a semicolon or
#' a new line, and the value is the last one's. What the expression prints
#' appears in R once it has ended.
#'
#' A handle does not survive the session: it is lost by [saveRDS()] or in a
#' saved workspace. Convert it with [as.character()] first.
#'
#' # What GP code cannot do
#' The expression can compute, and nothing else. It cannot read or write files,
#' run programs, load code, or read environment variables. Trying is an error.
#'
#' # Errors
#' Every error has class `zupari_error`. An error raised by PARI also has a
#' class made from PARI's name for it: a division by zero is `e_INV` in PARI and
#' has class `zupari_e_INV_error`. Others are `zupari_e_SYNTAX_error`,
#' `zupari_e_TYPE_error`, `zupari_e_DOMAIN_error`, `zupari_e_STACK_error` when
#' the computation needs more than [pari_options()] allows, `zupari_e_ARCH_error`
#' for what is switched off, and `zupari_e_MISC_error`. An argument that is not
#' valid raises `zupari_argument_error`. PARI works normally after an error.
#'
#' @param text A GP expression: one string.
#' @return A handle of class `zupari_gen`, or `NULL`, invisibly, when the
#'   expression has no value, like a loop. Printing a handle shows its value.
#'   [Arithmetic][zupari_ops] works on it, and [as.double()][as.double.zupari_gen]
#'   and [as.character()][as.character.zupari_gen] convert it.
#' @export
#' @examples
#' pari("2^127 - 1")
#' pari("factor(2^64 + 1)")
#'
#' # Definitions stay
#' pari("area(a, b) = a * b")
#' pari("area(6, 7)")
#'
#' tryCatch(
#'   pari("1 / 0"),
#'   zupari_e_INV_error = function(e) conditionMessage(e)
#' )
pari <- function(text) {
  call <- sys.call()
  text <- check_text(text, call)
  value <- native(zupari_eval, text, Cstack_info(), call = call)
  if (is.null(value)) invisible(NULL) else value
}

check_text <- function(text, call) {
  if (!is.character(text) || length(text) != 1L || is.na(text)) {
    stop_zupari("argument", "`text` must be one string, and not NA", call)
  }
  text <- enc2utf8(as.vector(text))
  if (!validUTF8(text)) {
    stop_zupari("argument", "`text` is not valid text in its encoding", call)
  }
  text
}
