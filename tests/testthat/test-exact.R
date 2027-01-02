# "Exact" here is checked with numbers that are written as powers of two in GP,
# each at, just inside and just outside what the R type can hold.

test_that("as.integer() covers R's range and stops at its ends", {
  top <- .Machine$integer.max
  expect_identical(as.integer(pari("2^31 - 2")), top - 1L)
  expect_identical(as.integer(pari("2^31 - 1")), top)
  expect_identical(as.integer(pari("2^31 - 1.")), top)
  expect_identical(as.integer(pari("-2^31 + 2")), -top + 1L)
  expect_identical(as.integer(pari("-2^31 + 1")), -top)
  # -2^31 has the bits of NA
  for (code in c(
    "2^31",
    "-2^31",
    "-2^31 - 1",
    "2^31 + 1",
    "2^32",
    "2^64",
    "2^64 + 1",
    "2.^31",
    "1/2",
    "-1/3",
    "0.5",
    "2^31 - 1/2",
    "10^400"
  )) {
    expect_error(
      as.integer(pari(code)),
      class = "zupari_inexact_error",
      info = code
    )
  }
  expect_identical(
    via_pari(c(top - 1L, top, -top)),
    "[2147483646, 2147483647, -2147483647]"
  )
  expect_identical(
    via_pari(c(top, top + 1, -top - 1, -top - 2)),
    "[2147483647, 2147483648, -2147483648, -2147483649]"
  )
})

test_that("as.double() is exact around 2^53", {
  for (sign in c(1, -1)) {
    at <- function(code) as.double(sign * pari(code))
    expect_identical(at("2^53 - 1"), sign * 9007199254740991)
    expect_identical(at("2^53"), sign * 9007199254740992)
    expect_error(at("2^53 + 1"), class = "zupari_inexact_error")
    expect_identical(at("2^53 + 2"), sign * 9007199254740994)
    expect_error(at("2^54 + 2"), class = "zupari_inexact_error")
    expect_identical(at("2^54 + 4"), sign * (2^54 + 4))
    # the same mantissas as fractions and as real numbers
    for (form in c("(%s) / 2^90", "(%s) * 1.")) {
      scale <- if (grepl("/", form)) 2^-90 else 1
      at <- function(code) as.double(sign * pari(sprintf(form, code)))
      expect_identical(at("2^53 - 1"), sign * (2^53 - 1) * scale)
      expect_identical(at("2^53"), sign * 2^53 * scale)
      expect_error(at("2^53 + 1"), class = "zupari_inexact_error")
      expect_identical(at("2^53 + 2"), sign * (2^53 + 2) * scale)
    }
  }
})

test_that("a double beyond 2^53 - 1 is refused wherever it enters", {
  x <- pari("1")
  for (sign in c(1, -1)) {
    for (size in c(2^53 - 2, 2^53 - 1)) {
      value <- sign * size
      expect_identical(via_pari(value), sprintf("%.0f", value))
      expect_identical(as.double(as.pari(c(1, value))), c(1, value))
      expect_identical(as.double(as.pari(matrix(value))), matrix(value))
      expect_identical(as.double(x * value), value)
      expect_true(as.pari(value) == value)
    }
    for (size in c(2^53, 2^53 + 2, 2^60, .Machine$double.xmax)) {
      value <- sign * size
      enter <- list(
        as.pari,
        function(v) as.pari(c(1, v)),
        function(v) as.pari(matrix(c(v, 1), 1)),
        function(v) as.pari(list(1, v)),
        function(v) x + v,
        function(v) v - x,
        function(v) x == v,
        function(v) x^v
      )
      for (f in enter) {
        expect_error(f(value), class = "zupari_argument_error")
      }
      # asked for by name, the binary value is taken
      expect_identical(as.double(pari_real(value, 38)), value)
    }
  }
})

test_that("2^127 - 1 computed by R is refused, and as text it is the prime", {
  e <- tryCatch(as.pari(2^127 - 1), error = identity)
  expect_s3_class(e, "zupari_argument_error")
  expect_match(conditionMessage(e), "pari(\"2^127 - 1\")", fixed = TRUE)
  expect_error(pari("0") + (2^127 - 1), class = "zupari_argument_error")
  # M127, from Lucas in 1876
  expect_identical(
    via_pari("2^127 - 1"),
    "170141183460469231731687303715884105727"
  )
  # out is another matter: this double is exact
  expect_identical(as.double(pari("2^100")), 2^100)
})

test_that("as.double() covers the largest doubles and stops there", {
  top <- .Machine$double.xmax
  for (form in c("%s", "-(%s)", "1. * (%s)")) {
    sign <- if (startsWith(form, "-")) -1 else 1
    at <- function(code) as.double(pari(sprintf(form, code)))
    expect_identical(at("2^1024 - 2^971"), sign * top)
    expect_identical(at("2^1024 - 2^972"), sign * (top - 2^971))
    expect_identical(at("2^1023"), sign * 2^1023)
    for (code in c("2^1024 - 2^970", "2^1024", "2^1024 + 2^971", "2^5000")) {
      expect_error(at(code), class = "zupari_inexact_error", info = code)
    }
  }
  for (code in c("2^1024 - 2^971 + 1", "2^1024 - 2^971 - 1")) {
    expect_error(as.double(pari(code)), class = "zupari_inexact_error")
  }
  # only pari_real() takes them in
  expect_true(pari_real(top, 38) == pari("2^1024 - 2^971"))
  expect_true(pari_real(-top, 38) == pari("-2^1024 + 2^971"))
})

test_that("as.double() covers the smallest doubles and stops there", {
  least <- 2^-1074
  normal <- .Machine$double.xmin # 2^-1022
  for (form in c("%s", "-(%s)", "1. * (%s)")) {
    sign <- if (startsWith(form, "-")) -1 else 1
    at <- function(code) as.double(pari(sprintf(form, code)))
    expect_identical(at("2^-1074"), sign * least)
    expect_identical(at("3 / 2^1074"), sign * 3 * least)
    expect_identical(at("2^-1022 - 2^-1074"), sign * (normal - least))
    expect_identical(at("2^-1022"), sign * normal)
    expect_identical(at("2^-1022 + 2^-1074"), sign * (normal + least))
    for (code in c(
      "2^-1075",
      "3 / 2^1075",
      "2^-1022 - 2^-1075",
      "2^-1022 + 2^-1075",
      "2^-5000"
    )) {
      expect_error(at(code), class = "zupari_inexact_error", info = code)
    }
  }
  for (x in c(least, 3 * least, normal - least, normal, normal + least)) {
    expect_identical(as.double(pari_real(x, 1)), x)
    expect_true(pari_real(x, 38) == pari(paste0("1. * ", exact_gp(x))))
  }
})

test_that("zero is zero, and minus zero is zero too", {
  expect_identical(via_pari(c(0, -0)), "[0, 0]")
  zero <- as.double(pari_real(-0, 20))
  expect_identical(1 / zero, Inf)
  for (code in c("0", "0.", "1.5 - 1.5", "0/5")) {
    expect_identical(as.double(pari(code)), 0)
    expect_identical(as.integer(pari(code)), 0L)
  }
})

test_that("a number that no double equals is an error, never a rounded value", {
  for (code in c(
    "1/3",
    "1/10",
    "0.1",
    "Pi",
    "2^100 + 1",
    "1/(2^60 + 1)",
    "6/10",
    "1/6"
  )) {
    expect_error(
      as.double(pari(code)),
      class = "zupari_inexact_error",
      info = code
    )
  }
  # nothing of a vector is delivered, and the message has the place
  e <- tryCatch(as.double(pari("[1, 2, 1/3, 4]")), error = identity)
  expect_s3_class(e, "zupari_inexact_error")
  expect_match(conditionMessage(e), "entry 3")
  e <- tryCatch(as.integer(pari("[1, 2; 3, 1/2]")), error = identity)
  expect_match(conditionMessage(e), "entry 4")
})

test_that("what is not a real number is not converted", {
  for (code in c(
    "Mod(2, 7)",
    "x",
    "x^2 + 1",
    "I",
    "oo",
    "-oo",
    "\"1\"",
    "1 + O(5^3)",
    "ffgen(8)",
    "[1, [2]]",
    "[1, x]",
    "quadgen(5)",
    "x -> x",
    "Map([\"a\", 1; \"b\", 2])",
    "1/x",
    "Qfb(1, 2, 3)"
  )) {
    value <- pari(code)
    expect_error(as.double(value), class = "zupari_type_error", info = code)
    expect_error(as.integer(value), class = "zupari_type_error", info = code)
  }
})

test_that("R values that are not exact numbers are refused", {
  h <- pari("1")
  bad <- list(
    NA,
    NA_integer_,
    NA_real_,
    NaN,
    Inf,
    -Inf,
    NA_character_,
    0.5,
    1 + 2^-52,
    2^51 + 0.5,
    5e-324,
    c(1, NA),
    c(1, Inf),
    c(1, 1.5),
    c(1L, NA),
    c("1", NA),
    matrix(c(1, NaN), 1),
    list(1, 0.5),
    list(1, NULL),
    TRUE,
    1i,
    as.raw(1),
    NULL,
    quote(x),
    sum,
    factor("1"),
    Sys.Date(),
    structure(1, class = "integer64"),
    data.frame(a = 1),
    array(1:8, c(2, 2, 2)),
    structure(list(1, 2), dim = 1:2)
  )
  for (x in bad) {
    expect_error(
      as.pari(x),
      class = "zupari_argument_error",
      info = deparse(x)[[1]]
    )
  }
  # the operators convert by the same rule
  for (x in list(NA, NaN, Inf, 0.5, NULL, TRUE)) {
    expect_error(h + x, class = "zupari_argument_error")
    expect_error(x == h, class = "zupari_argument_error")
  }
  invalid <- "\"\xff\""
  Encoding(invalid) <- "UTF-8"
  expect_error(as.pari(invalid), class = "zupari_argument_error")
})

test_that("pari_real() refuses what it cannot hold exactly or read", {
  for (x in list(
    NA,
    NA_real_,
    NaN,
    Inf,
    -Inf,
    NA_integer_,
    NA_character_,
    TRUE,
    NULL,
    list(1),
    factor(1),
    1i,
    pari("1"),
    Sys.Date(),
    c(1, NA),
    "",
    "abc",
    "1/3",
    "0x10",
    "1e",
    ".",
    "1.2.3",
    " 1",
    "1 ",
    "1\n",
    "--1",
    "Inf",
    "NaN",
    "1,5",
    "e5",
    "Pi",
    "1e1234567890"
  )) {
    expect_error(
      pari_real(x, 38),
      class = "zupari_argument_error",
      info = deparse(x)[[1]]
    )
  }
  # nine digits of exponent are read, ten are not
  expect_identical(
    as.character(pari_real("1e999999999", 38) / pari("1e999999998")),
    as.character(pari("10."))
  )
  expect_error(pari_real(1), class = "zupari_argument_error")
  for (precision in list(
    0,
    -1,
    1.5,
    NA,
    Inf,
    1e9 + 1,
    .Machine$integer.max + 1,
    "38",
    c(1, 2),
    NULL
  )) {
    expect_error(pari_real(1, precision), class = "zupari_argument_error")
  }
  expect_identical(as.double(pari_real(1, 1)), 1)
  expect_error(pari_real("1e10", 1e9), class = "zupari_e_STACK_error")
})

test_that("a handle without a value is refused by every conversion", {
  file <- tempfile()
  on.exit(unlink(file))
  saveRDS(pari("1"), file)
  dead <- readRDS(file)
  live <- pari("1")
  uses <- list(
    as.integer,
    as.double,
    as.list,
    via_pari,
    abs,
    floor,
    function(x) x + 1,
    function(x) 1 + x,
    function(x) live == x,
    function(x) -x,
    function(x) live + list(1, x)
  )
  for (use in uses) {
    expect_error(use(dead), class = "zupari_handle_error")
    expect_error(
      use(structure(1, class = "zupari_gen")),
      class = "zupari_handle_error"
    )
  }
  expect_identical(as.integer(live), 1L)
})
