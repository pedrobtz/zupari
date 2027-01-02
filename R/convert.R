#' Convert an R value to a PARI value
#'
#' Makes a handle from a number, a vector, a matrix or a list, so that PARI does
#' the arithmetic that follows.
#'
#' Use `as.pari()` for a value that R has, and [pari()] to run GP code. In
#' `as.pari(2)^128 + 1` the calculation is R's own notation, and PARI does it
#' exactly.
#'
#' The named functions, such as [pari_isprime()], and [pari_call()] convert their
#' arguments in this way already, and so do the [operators][zupari_ops] when one
#' side is a handle. They need no `as.pari()`.
#'
#' # What converts
#' * Integers, and whole doubles up to `2^53 - 1` in size, become integers. A
#'   fraction needs [pari_real()], which asks for a precision.
#' * A vector of length one is a number, and any other length a row vector.
#' * A matrix becomes a matrix, and a list a vector of its converted entries.
#' * Text is read as a GP expression, one value for each string.
#' * A handle is returned as it is.
#'
#' R computes an argument before PARI sees it, and rounds: in R, `2^127 - 1` is
#' `2^127`. So a double beyond `2^53 - 1` is an error. Write such a number as text,
#' or start from a small one: `as.pari(2)^127 - 1`.
#'
#' @param x An R value, text or a handle.
#' @return A handle of class `zupari_gen`. Other values, such as `NA`, infinities,
#'   `TRUE`, `NULL` and objects with a class, raise an error of class
#'   `zupari_argument_error`.
#' @seealso [as.double()][as.double.zupari_gen] and
#'   [as.list()][as.list.zupari_gen] for the way back.
#' @export
#' @examples
#' as.pari(2)^128 + 1
#' as.pari(c(3, 1, 2))
#' as.pari(matrix(1:4, 2))^10
#' as.pari("2^127 - 1")
as.pari <- function(x) {
  call <- sys.call()
  x <- check_value(x, call)
  if (inherits(x, "zupari_gen")) {
    return(native(zupari_check, x, call = call))
  }
  native(zupari_value, x, 0L, Cstack_info(), call = call)
}

#' Real numbers with a stated precision
#'
#' Makes PARI real numbers of a precision that you choose. A double with a
#' fraction, such as `0.1`, enters PARI only this way.
#'
#' A double is taken at its exact binary value. So `pari_real(0.1, 38)` is not
#' one tenth: it is the double that R writes as `0.1`, which differs from one
#' tenth after 17 digits. Text is read as the decimal number it spells, so
#' `pari_real("0.1", 38)` is one tenth to 38 digits. Use text when you mean the
#' decimal number, and `pari("1/10")` when you mean the exact fraction.
#'
#' PARI holds a real number in a whole number of 64-bit words, so it may keep more
#' digits than `precision`, and never fewer. That is always enough for a double,
#' which is never rounded. Printing uses the digits that [pari_options()] sets.
#'
#' @param x Finite doubles or integers, or text such as `"0.1"`, `"-2"` or
#'   `"1.5e-30"`. An exponent has at most nine digits. A vector of length one
#'   gives a number, a longer one a row vector, and a matrix a matrix.
#' @param precision Decimal digits to hold: a whole number from 1 to 1e9. There
#'   is no default.
#' @return A handle of class `zupari_gen`. Other values of `x`, `NA` and
#'   infinities included, raise an error of class `zupari_argument_error`.
#' @seealso [as.double.zupari_gen()] for the way back.
#' @export
#' @examples
#' pari_real(0.1, 38)
#' pari_real("0.1", 38)
#'
#' # The double comes back as it was. One tenth does not fit a double.
#' as.double(pari_real(0.1, 38)) == 0.1
#' tryCatch(
#'   as.double(pari_real("0.1", 38)),
#'   zupari_inexact_error = function(e) conditionMessage(e)
#' )
pari_real <- function(x, precision) {
  call <- sys.call()
  if (missing(precision)) {
    stop_zupari(
      "argument",
      "`precision` must be given: it has no default",
      call
    )
  }
  precision <- parse_precision(precision, call)
  if (!is.numeric(x) && !is.character(x)) {
    stop_zupari("argument", "`x` must be numbers or text", call)
  }
  x <- check_value(x, call, real = TRUE)
  if (is.integer(x)) {
    storage.mode(x) <- "double"
  }
  native(zupari_value, x, as.integer(precision), Cstack_info(), call = call)
}

#' Convert a PARI value to an R number or list
#'
#' `as.integer()` and `as.double()` give R numbers that are equal to PARI's, or
#' raise an error. They never round. `as.list()` splits a vector or a matrix into
#' handles.
#'
#' # Numbers
#' Integers, fractions and real numbers convert. `1/2` and `2^100` have a double
#' that is exactly equal; `1/3` and `2^100 + 1` do not, and raise an error of class
#' `zupari_inexact_error`. So does a number outside the range of the R type. A
#' real number is compared in full, so `pari("0.1")` raises the error too: no
#' double is equal to 38 digits of one tenth.
#'
#' A vector or a list of PARI gives a vector, and a matrix gives a matrix.
#' PARI does not know how many rows a matrix without columns has, so that one
#' becomes 0 by 0.
#'
#' Nothing else is a number here: a polynomial, a complex number, an infinity or
#' a value such as `Mod(2, 7)` raises an error of class `zupari_type_error`.
#'
#' A double beyond `2^53 - 1` that comes out is exact, but it is refused on the way
#' back in, because R may have rounded it before PARI sees it. See [zupari_ops].
#'
#' # A rounded double, on purpose
#' Round in PARI first, and say how much. `floor(x * "2^54") / "2^54"` is `x` cut to
#' 54 binary places, which is exact as a fraction, and fits a double while
#' `x` is less than one half. Use fewer places for a larger `x`.
#'
#' # Lists
#' `as.list()` gives a handle for each entry of a vector or a list, and for each
#' column of a matrix. Any other value gives a list of one handle.
#'
#' @param x A handle from [pari()].
#' @param ... Not used.
#' @return An integer vector or matrix, a double vector or matrix, or a list of
#'   handles.
#' @name as.double.zupari_gen
#' @examples
#' as.integer(pari("10!"))
#' as.double(pari("[1/2, 2^100]"))
#' as.list(pari("factor(2^64 + 1)"))
#'
#' x <- pari("1/3")
#' tryCatch(
#'   as.double(x),
#'   zupari_inexact_error = function(e) conditionMessage(e)
#' )
#' as.double(floor(x * "2^54") / "2^54")
NULL

#' @rdname as.double.zupari_gen
#' @export
as.integer.zupari_gen <- function(x, ...) {
  native(zupari_numbers, x, TRUE, Cstack_info(), call = sys.call())
}

#' @rdname as.double.zupari_gen
#' @export
as.double.zupari_gen <- function(x, ...) {
  native(zupari_numbers, x, FALSE, Cstack_info(), call = sys.call())
}

#' @rdname as.double.zupari_gen
#' @export
as.list.zupari_gen <- function(x, ...) {
  native(zupari_elements, x, Cstack_info(), call = sys.call())
}

# The one rule for an R value on its way into PARI: exact, or an error. Returns
# what gen.c can read without a check of its own. `real` is for pari_real(),
# where a fraction is allowed and text is a decimal number.
check_value <- function(x, call, real = FALSE) {
  if (inherits(x, "zupari_gen")) {
    if (typeof(x) != "externalptr") {
      stop_zupari("handle", "this is not a handle that pari() made", call)
    }
    return(x)
  }
  refuse <- function(...) stop_zupari("argument", paste0(...), call)
  # A class can change what the numbers mean, as it does for a factor, a date
  # or a 64-bit integer.
  if (is.object(x)) {
    refuse("an object of class \"", class(x)[[1L]], "\" has no PARI value")
  }
  if (length(dim(x)) > 2L) {
    refuse("an array of more than two dimensions has no PARI value")
  }
  if (is.atomic(x) && anyNA(x)) {
    refuse("NA and NaN have no PARI value")
  }
  switch(
    typeof(x),
    integer = NULL,
    double = {
      if (any(is.infinite(x))) {
        refuse("an infinity has no PARI value here: PARI writes it as oo")
      }
      if (!real && any(x != trunc(x))) {
        refuse(
          "a number with a fraction needs pari_real(), which sets its precision"
        )
      }
      if (!real && any(abs(x) > max_whole)) {
        refuse(
          "a double beyond 2^53 - 1 may not be the number that was written: ",
          "give it as text, such as pari(\"2^127 - 1\")"
        )
      }
    },
    character = {
      x <- check_strings(x, call)
      if (real && !all(grepl(decimal, x))) {
        refuse("text must be a decimal number, such as \"-1.5e3\"")
      }
    },
    list = {
      if (!is.null(dim(x))) {
        refuse("a list with dimensions has no PARI value")
      }
      x <- lapply(x, check_value, call)
    },
    refuse("a value of type \"", typeof(x), "\" has no PARI value")
  )
  x
}

# R computes an argument before it is seen here: 2^127 - 1 arrives as 2^127, and
# 2^53 + 1 as 2^53. Below 2^53 no two whole numbers share a double.
max_whole <- 2^53 - 1

decimal <- "^[+-]?([0-9]+[.]?[0-9]*|[.][0-9]+)([eE][+-]?[0-9]{1,9})?$"

# GP reads UTF-8.
check_strings <- function(x, call) {
  x <- enc2utf8(x)
  if (!all(validUTF8(x))) {
    stop_zupari("argument", "text is not valid in its encoding", call)
  }
  x
}
