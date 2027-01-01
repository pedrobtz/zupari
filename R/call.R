#' Call any GP function by name
#'
#' `pari_call()` calls one of the functions of GP, PARI's language, with R values,
#' handles or text. `pari_get()` reads a part of a structure, such as the class
#' group of a number field: it is `x.name` in GP.
#'
#' # Arguments
#' Arguments go by position, in the order of GP's own manual. PARI's table of
#' functions has no names for them, so a named argument is an error.
#'
#' Each argument becomes a PARI value by the rule that the package has
#' everywhere. Whole numbers are exact, and a fraction needs [pari_real()]. A
#' vector of length one is a number, a longer one a row vector, and a matrix a
#' matrix. Text is read as a GP expression, so `"x^2 + 1"` is a polynomial and
#' `"2^127 - 1"` the exact number. A flag is a number, as in GP: `TRUE` and
#' `FALSE` are an error.
#'
#' A function that needs text takes it quoted for GP: `'"abc"'`, with GP's double
#' quotes inside R's single ones. A function can be an argument too, as in
#' `pari_call("apply", "n -> n^2", 1:3)`.
#'
#' `NULL` leaves out an argument that GP lets you leave out. So
#' `pari_call("bnfinit", "x^2 + 23", NULL, "[0.1]")` is `bnfinit(x^2 + 23, , [0.1])`.
#' Arguments at the end can simply be omitted.
#'
#' The precision of real numbers is the one that [pari_options()] sets.
#'
#' # Functions of your own
#' A function that [pari()] defined can be called in the same way. It works on
#' copies, so it never changes the value behind a handle.
#'
#' # Structures
#' A number field or an elliptic curve is a vector in PARI, in which PARI also keeps
#' what it computes later. So its printed text can grow after a call. Its parts do not
#' change: read them with `pari_get()`.
#'
#' # What cannot be called
#' Some functions take a piece of GP code or a variable and not a value: `sum`,
#' `for`, `intnum`, `if` and `listput` are examples. They raise an error of class
#' `zupari_function_error`. Write the whole call as text instead, as in
#' `pari("sum(k = 1, 10, k^2)")`. The same holds for a single argument of that
#' kind, such as the `&n` of `issquare(x, &n)`, when it is given.
#'
#' What [pari()] may not do, such as reading a file, is refused here too.
#'
#' @param name The name of a GP function, or of a member function for
#'   `pari_get()`: one string, such as `"isprime"` or `"disc"`.
#' @param ... The arguments, without names. `NULL` leaves one out.
#' @param x A handle, such as a number field or an elliptic curve. An R value or
#'   text is converted first.
#' @return A handle of class `zupari_gen`, or `NULL`, invisibly, when the function
#'   gives no value, like `print`.
#'
#'   An unknown name raises an error of class `zupari_function_error`, and
#'   arguments that do not fit one of class `zupari_argument_error`. Errors of
#'   PARI itself have the classes that [pari()] lists.
#' @export
#' @examples
#' pari_call("isprime", "2^127 - 1")
#' pari_call("polcoef", "(x + 1)^10", 5)
#'
#' # Text for GP has quotes of its own
#' pari_call("strprintf", '"%d is prime"', 7)
#'
#' # A function of your own
#' pari("area(a, b) = a * b")
#' pari_call("area", 6, 7)
#'
#' # The parts of a number field
#' field <- pari_call("bnfinit", "x^2 + 23")
#' pari_get(field, "disc")
#' pari_get(field, "clgp")
pari_call <- function(name, ...) {
  call <- sys.call()
  call_pari(check_name(name, call), list(...), call)
}

#' @rdname pari_call
#' @export
pari_get <- function(x, name) {
  call <- sys.call()
  call_pari(paste0("_.", check_name(name, call)), list(x), call)
}

call_pari <- function(name, args, call) {
  if (any(nzchar(names(args)))) {
    stop_zupari(
      "argument",
      "arguments of a GP function have no names: give them in GP's order",
      call
    )
  }
  given <- !vapply(args, is.null, NA)
  args[given] <- lapply(args[given], check_value, call)
  value <- native(zupari_call, name, unname(args), Cstack_info(), call = call)
  if (is.null(value)) invisible(NULL) else value
}

check_name <- function(name, call) {
  if (
    !is.character(name) ||
      length(name) != 1L ||
      !grepl("^[A-Za-z][A-Za-z0-9_]*$", name)
  ) {
    stop_zupari(
      "argument",
      "`name` must be one name of a GP function, such as \"isprime\"",
      call
    )
  }
  as.vector(name)
}

# PARI's own table, for the test that calls one function of each signature. The
# names that are not for users are operators and helpers of PARI, like "_+_".
gp_functions <- function() {
  table <- native(zupari_functions, call = NULL)
  names(table) <- c("name", "signature")
  table <- as.data.frame(table)
  table[grepl("^[A-Za-z]", table$name), ]
}
