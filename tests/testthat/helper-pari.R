# The value of a GP expression, in full.
gp <- function(text) as.character(pari(text))

# A handle has the value of a GP expression.
expect_gp <- function(x, code) {
  testthat::expect_identical(as.character(x), gp(code), info = code)
}

# Every test shares one PARI, so options set in a test are put back after it.
local_pari_options <- function(..., frame = parent.frame()) {
  old <- pari_options(...)
  do.call(
    "on.exit",
    list(bquote(do.call(pari_options, .(old))), add = TRUE),
    envir = frame
  )
}

# What the code prints, and what it writes to the error stream.
capture_all <- function(code) {
  err <- utils::capture.output(
    out <- utils::capture.output(code),
    type = "message"
  )
  list(out = out, err = err)
}

# The package's one way in, and the way back as text.
to_pari <- function(x) {
  reply(.Call(zupari_value, check_value(x, NULL), 0L, Cstack_info()), NULL)
}
via_pari <- function(x) as.character(to_pari(x))

# Random numbers that are the same in every run, without changing the stream.
local_seed <- function(seed, frame = parent.frame()) {
  old <- globalenv()$.Random.seed
  restore <- if (is.null(old)) {
    quote(rm(".Random.seed", envir = globalenv()))
  } else {
    bquote(assign(".Random.seed", .(old), envir = globalenv()))
  }
  do.call("on.exit", list(restore, add = TRUE), envir = frame)
  set.seed(seed)
}

# Doubles from random bits, so of every size, some of them subnormal.
random_doubles <- function(n) {
  bytes <- matrix(as.raw(sample(0:255, 8 * n, replace = TRUE)), nrow = 8)
  small <- seq_len(n %/% 8)
  bytes[7, small] <- bytes[7, small] & as.raw(0x0f)
  bytes[8, small] <- bytes[8, small] & as.raw(0x80)
  x <- readBin(as.vector(bytes), "double", n, endian = "little")
  x[is.finite(x)]
}

# The same number as an exact GP expression, from the bits that C prints.
exact_gp <- function(x) {
  hex <- sprintf("%a", x)
  parts <- regmatches(hex, regexec("^(-?)0x([01])[.]?([0-9a-f]*)p([+-][0-9]+)$", hex))
  vapply(parts, function(p) {
    sprintf("%s0x%s%s * 2^(%s - %d)", p[[2]], p[[3]], p[[4]], p[[5]], 4L * nchar(p[[4]]))
  }, "")
}
