#' PARI's memory and precision
#'
#' Reads or changes the options of the running PARI. Handles that exist stay
#' valid.
#'
#' PARI computes on a stack of its own, which grows when it is needed. A
#' computation that needs more than `stack_max` raises an error of class
#' `zupari_e_STACK_error`. Raising `stack_max` costs nothing until a computation
#' uses it: it takes address space, not memory.
#'
#' PARI rounds `stack_max` up to whole pages of memory. If the system cannot
#' give that much, PARI warns and takes less, so read the option back after
#' asking for a lot.
#'
#' @param stack Bytes of stack every call starts with. `"8M"` by default.
#' @param stack_max Bytes the stack may grow to. `"1G"` by default. At least
#'   `stack`.
#' @param precision Decimal digits of a real number, such as the value of `Pi`.
#'   38 by default.
#'
#'   The two sizes are whole numbers, or text with a unit: `"64M"`. As in GP,
#'   `k`, `M`, `G` and `T` are powers of 1000. An option that is `NULL` keeps its
#'   value.
#' @return A list of `stack`, `stack_max` and `precision`, in bytes and digits.
#'   When an option is set, the list has the old values and is invisible.
#' @export
#' @examples
#' old <- pari_options(stack_max = "2G", precision = 60)
#' pari("Pi")
#'
#' # Put the old values back
#' do.call(pari_options, old)
#' str(pari_options())
pari_options <- function(stack = NULL, stack_max = NULL, precision = NULL) {
  call <- sys.call()
  old <- read_options(NULL, call)
  if (is.null(stack) && is.null(stack_max) && is.null(precision)) {
    return(old)
  }
  new <- old
  if (!is.null(stack)) {
    new$stack <- parse_size(stack, "stack", call)
  }
  if (!is.null(stack_max)) {
    new$stack_max <- parse_size(stack_max, "stack_max", call)
  }
  if (!is.null(precision)) {
    new$precision <- parse_precision(precision, call)
  }
  if (new$stack > new$stack_max) {
    stop_zupari("argument", "`stack` must not be more than `stack_max`", call)
  }
  read_options(unlist(new), call)
  invisible(old)
}

# The options in force, after setting them to `wanted` unless that is NULL.
read_options <- function(wanted, call) {
  values <- native(zupari_options, wanted, call = call)
  names(values) <- c("stack", "stack_max", "precision")
  as.list(values)
}

min_size <- 10000
# Whole numbers up to here are exact, and it is more than any address space.
max_size <- 2^53
# More than any computation can use, and a C int holds it.
max_precision <- 1e9

parse_size <- function(x, name, call) {
  size <- NA_real_
  if (
    is.character(x) && length(x) == 1L && grepl("^[0-9]{1,15}[kKmMgGtT]?$", x)
  ) {
    unit <- sub("^[0-9]+", "", x)
    size <- as.numeric(sub("[^0-9]$", "", x)) *
      1000^match(toupper(unit), c("", "K", "M", "G", "T"), nomatch = 1L) /
      1000
  } else if (is.numeric(x) && length(x) == 1L) {
    size <- as.numeric(x)
  }
  if (!is_whole(size, min_size, max_size)) {
    stop_zupari(
      "argument",
      paste0(
        "`",
        name,
        "` must be a whole number of bytes, at least 10000, ",
        "or text such as \"64M\""
      ),
      call
    )
  }
  size
}

parse_precision <- function(x, call) {
  if (!is.numeric(x) || length(x) != 1L || !is_whole(x, 1, max_precision)) {
    stop_zupari(
      "argument",
      "`precision` must be a whole number of digits, from 1 to 1e9",
      call
    )
  }
  as.numeric(x)
}

is_whole <- function(x, min, max) {
  is.finite(x) && x >= min && x <= max && x == trunc(x)
}
