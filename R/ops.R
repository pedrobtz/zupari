#' Arithmetic and comparison of PARI values
#'
#' The operators work on handles, and on a handle with an R value. PARI computes
#' the result, so it is exact when the operands are.
#'
#' @details
#' An R value on one side is converted first, by the rule that the package has
#' everywhere: integers and whole doubles are exact, and a fraction is an error.
#' Write `x / 2` or use [pari_real()] instead of `x * 0.5`.
#'
#' A double beyond `2^53 - 1` in size is an error too. R computes `2^127 - 1` before
#' PARI sees it, and the result is `2^127`. Write such a number as text:
#' `x + "2^127 - 1"`, or `pari("2^127 - 1")`.
#'
#' A vector becomes a row
#' vector, a matrix a matrix, a list a vector of its entries, and text is read as
#' a GP expression.
#'
#' # What differs from R
#' * `/` on integers gives an exact fraction.
#' * `%%` and `%/%` follow PARI: a remainder is never negative. R gives it the
#'   sign of the divisor, so the two differ when the divisor is negative.
#'   `-7 %% -3` is 2 in PARI and -1 in R. For integers
#'   `x == (x %/% y) * y + x %% y` in both.
#' * A fraction modulo an integer is the residue class in PARI: `1/3 %% 7` is 5,
#'   because 3 times 5 is 1 modulo 7.
#' * `*` and `^` on matrices are the product and the power of matrices, and adding
#'   a number to a matrix adds it to the diagonal. Vectors add entry by entry, and
#'   have no product.
#' * `==` and `!=` compare whole values, so the answer is one `TRUE` or `FALSE`
#'   also for vectors. It is the answer of GP's `==`, for which
#'   `Mod(1, 3) == 4` is true.
#' * `<`, `<=`, `>` and `>=` need real values or strings. Anything else is an
#'   error.
#' * `^` with a whole exponent is exact. With a fraction, `x^pari("1/2")` is a
#'   real number of the precision that [pari_options()] sets, unless the power is
#'   exact.
#'
#' `abs()`, `sign()`, `floor()`, `ceiling()` and `trunc()` call the PARI function
#' of the same meaning. `&`, `|`, `!` and the other functions of R's
#' [Math][groupGeneric] group raise an error of class `zupari_argument_error`.
#' Use [pari_call()] for them, as in `pari_call("exp", x)`.
#'
#' @param e1,e2 Handles from [pari()], or one handle and one R value.
#' @param x A handle from [pari()].
#' @param ... Not used.
#' @return A handle, or `TRUE` or `FALSE` for a comparison.
#' @name zupari_ops
#' @aliases Ops.zupari_gen Math.zupari_gen
#' @examples
#' x <- pari("2^128 + 1")
#' x - 1
#' x / 3
#' x %% 1000
#' x > "2^128"
#' -pari("7 / 2") + 1L
#' floor(pari("7/2"))
NULL

#' @rdname zupari_ops
#' @export
Ops.zupari_gen <- function(e1, e2) {
  call <- sys.call()
  call[[1L]] <- as.name(.Generic)
  name <- switch(.Generic, "%%" = "%", "%/%" = "\\", .Generic)
  if (name %in% c("&", "|", "!")) {
    stop_zupari(
      "argument",
      paste0("`", name, "` is not defined for PARI values"),
      call
    )
  }
  args <- if (missing(e2)) list(e1) else list(e1, e2)
  if (name == "+" && length(args) == 1L) {
    return(native(zupari_check, e1, call = call))
  }
  operate(name, args, call)
}

#' @rdname zupari_ops
#' @export
Math.zupari_gen <- function(x, ...) {
  call <- sys.call()
  call[[1L]] <- as.name(.Generic)
  name <- switch(
    .Generic,
    abs = ,
    sign = ,
    floor = .Generic,
    ceiling = "ceil",
    trunc = "truncate",
    stop_zupari(
      "argument",
      paste0(
        "`",
        .Generic,
        "()` is not defined for PARI values: use pari_call()"
      ),
      call
    )
  )
  operate(name, list(x), call)
}

operate <- function(name, args, call) {
  args <- lapply(args, check_value, call)
  native(zupari_operate, name, args, Cstack_info(), call = call)
}
