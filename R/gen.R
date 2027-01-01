#' The value behind a handle, as text
#'
#' `as.character()` gives a value in full, as PARI writes it. `format()` and
#' `print()` cut that text to one line of the console.
#'
#' The text is GP source text: a GP string keeps its quotes. An exact value read
#' back with [pari()] is equal to the first. A real number is written with the
#' digits that [pari_options()] sets as `precision`, so it may lose some.
#'
#' @param x A handle from [pari()].
#' @param width The most columns to fill. Text that is longer ends in `...`.
#' @param ... Not used, except by `print()`, which passes it to `format()`.
#' @return `as.character()` and `format()` return one string. `print()` returns
#'   `x`, invisibly. All raise an error of class `zupari_handle_error` for a
#'   handle from another session, or from before the package was unloaded.
#' @name zupari_gen
#' @examples
#' x <- pari("100!")
#' x
#' as.character(x)
#' format(x, width = 20)
NULL

#' @rdname zupari_gen
#' @export
as.character.zupari_gen <- function(x, ...) {
  gen_text(x, sys.call())
}

#' @rdname zupari_gen
#' @export
format.zupari_gen <- function(x, width = getOption("width"), ...) {
  shorten(gen_text(x, sys.call()), width)
}

#' @rdname zupari_gen
#' @export
print.zupari_gen <- function(x, ...) {
  cat(format(x, ...), "\n", sep = "")
  invisible(x)
}

gen_text <- function(x, call) {
  text <- native(zupari_text, x, Cstack_info(), call = call)
  if (!validUTF8(text)) {
    Encoding(text) <- "bytes"
  }
  text
}

shorten <- function(text, width) {
  if (Encoding(text) == "bytes") {
    text <- printable(text)
  }
  if (nchar(text, "width") <= width) {
    return(text)
  }
  paste0(strtrim(text, max(width - 3, 0)), "...")
}
