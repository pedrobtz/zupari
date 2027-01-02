# The oracle is the R value that went in, and PARI's own text for what arrived.

test_that("integers, doubles, vectors and matrices arrive in PARI as given", {
  expect_identical(via_pari(7L), "7")
  expect_identical(via_pari(-7), "-7")
  expect_identical(via_pari(c(1, 2^50, -3)), "[1, 1125899906842624, -3]")
  expect_identical(via_pari(c(a = 1L, a = 2L)), "[1, 2]")
  expect_identical(via_pari(matrix(1:6, 2)), "[1, 3, 5; 2, 4, 6]")
  expect_identical(via_pari(matrix(5)), "Mat(5)")
  expect_identical(via_pari(integer()), "[]")
  expect_identical(via_pari(array(1:2, 2)), "[1, 2]")
  expect_identical(via_pari(matrix(0, 0, 3)), gp("matrix(0, 3)"))
})

test_that("integers and whole doubles come back as they were", {
  local_seed(5)
  n <- 300
  ints <- c(
    sample.int(.Machine$integer.max, n) * sample(c(-1L, 1L), n, TRUE),
    0L
  )
  # every size up to the largest whole double that is taken
  whole <- trunc(stats::runif(n, -1, 1) * 2^sample(1:53, n, TRUE))
  expect_identical(as.integer(as.pari(ints)), ints)
  expect_identical(as.double(as.pari(ints)), as.double(ints))
  # identical() takes -0 for 0
  expect_identical(as.double(as.pari(whole)), whole)
  # what arrived: C prints a whole double in full
  expect_identical(
    vapply(as.list(as.pari(whole)), as.character, ""),
    sub("^-0$", "0", sprintf("%.0f", whole))
  )
  m <- matrix(ints[1:12], 3)
  expect_identical(as.integer(as.pari(m)), m)
  expect_identical(as.double(as.pari(m + 0)), m + 0)
})

test_that("fractions come back from pari_real() as they were", {
  local_seed(6)
  x <- c(random_doubles(1200), 0.1, 1 / 3, .Machine$double.eps)
  expect_gt(sum(abs(x) < .Machine$double.xmin), 50)
  for (precision in c(1, 38, 100)) {
    expect_identical(as.double(pari_real(x, precision)), x)
  }
  # the value in PARI is the exact one of the bits
  some <- x[1:200]
  far <- Map(
    function(a, b) a == b,
    as.list(pari_real(some, 38) - exact_gp(some)),
    0
  )
  expect_true(all(unlist(far)))
  # and back from an exact fraction
  exact <- pari(paste0("[", paste(exact_gp(x), collapse = ","), "]"))
  expect_identical(as.double(exact), x)
  m <- matrix(x[1:6], 2)
  expect_identical(as.double(pari_real(m, 20)), m)
})

test_that("pari_real() reads a double by its bits and text by its digits", {
  local_pari_options(precision = 60)
  # 0.1 in full: Python's decimal.Decimal(0.1)
  expect_identical(
    as.character(pari_real(0.1, 60)),
    "0.100000000000000005551115123125782702118158340454101562500000"
  )
  expect_identical(
    as.character(pari_real("0.1", 60)),
    paste0("0.1", strrep("0", 59))
  )
  same <- c(
    "1",
    "-1",
    "+2.5",
    ".5",
    "5.",
    "-1.5e3",
    "1E-5",
    "0.1e+2",
    "1e-400",
    "123456789012345678901234567890"
  )
  for (text in same) {
    gp_text <- paste0("1. * ", sub("^[+]", "", text))
    expect_true(pari_real(text, 60) == pari(gp_text), info = text)
  }
  expect_identical(as.double(pari_real(c("0.5", "-2"), 10)), c(0.5, -2))
  expect_identical(as.double(pari_real(1:2, 10)), c(1, 2))
  expect_identical(gp("type(1.)"), "\"t_REAL\"")
  expect_match(as.character(pari_real(3L, 10)), "^3[.]0+$")
})

test_that("pari_real() holds the precision it was given", {
  # floor() is an error when the digits it needs are not there
  for (digits in c(19, 38, 57)) {
    x <- pari_real("0.1", digits)
    bits <- floor(digits * log2(10))
    expect_match(as.character(floor(x * sprintf("2^%d", bits))), "^[0-9]+$")
    expect_error(
      floor(x * sprintf("2^%d", bits + 70)),
      class = "zupari_e_PREC_error"
    )
  }
  # text longer than the precision is held at the precision
  long <- pari_real(paste0("0.", strrep("3", 200)), 19)
  expect_error(floor(long * "2^133"), class = "zupari_e_PREC_error")
})

test_that("text is GP source, one value for each string", {
  expect_identical(via_pari("x^2 + 1/3"), "x^2 + 1/3")
  expect_identical(via_pari(c("1 + 1", "\"a\"")), "[2, \"a\"]")
  expect_identical(
    via_pari(matrix(c("1/2", "x", "3", "4"), 2)),
    "[1/2, 3; x, 4]"
  )
  expect_identical(via_pari("\"caf\u00e9\""), "\"caf\u00e9\"")
  for (text in c("", "for(i = 1, 2, )")) {
    expect_error(as.pari(text), class = "zupari_argument_error")
  }
  expect_error(as.pari("1/0"), class = "zupari_e_INV_error")
  # a later text frees what an earlier one named, and reuses its memory
  expect_identical(
    via_pari(c(
      "zupari_l = vector(60, i, i); 1",
      "zupari_l",
      "kill(zupari_l); 2",
      "zupari_m = vector(60, i, -i); 3",
      "kill(zupari_m); 4"
    )),
    gp("[1, vector(60, i, i), 2, 3, 4]")
  )
})

test_that("lists and handles go in, and as.list() gives them back", {
  h <- pari("x^2 + 1")
  expect_identical(
    via_pari(list(1L, list("y", 2:3), h)),
    "[1, [y, [2, 3]], x^2 + 1]"
  )
  expect_identical(via_pari(list()), "[]")
  expect_identical(via_pari(list(5)), "[5]")
  expect_identical(via_pari(h), as.character(h))

  items <- as.list(pari("[1/2, \"a\", [3, 4], x]"))
  expect_identical(
    vapply(items, as.character, ""),
    c("1/2", "\"a\"", "[3, 4]", "x")
  )
  expect_identical(via_pari(items), "[1/2, \"a\", [3, 4], x]")
  columns <- as.list(pari("factor(2^64 + 1)"))
  expect_identical(
    vapply(columns, as.character, ""),
    c("[274177, 67280421310721]~", "[1, 1]~")
  )
  # an entry does not depend on what it came from
  rm(h)
  one <- as.list(pari("[2^100, 2^200]"))[[2]]
  gc()
  expect_identical(as.character(one), gp("2^200"))
  # the other shapes
  text <- function(code) vapply(as.list(pari(code)), as.character, "")
  expect_identical(text("[1, 2]~"), c("1", "2"))
  expect_identical(text("Vecsmall([1, -2])"), c("1", "-2"))
  expect_identical(text("List([1, [2]])"), c("1", "[2]"))
  expect_identical(text("x + 1"), "x + 1")
  for (empty in c("[]", "List()", "matrix(0, 0)", "Vecsmall([])")) {
    expect_identical(as.list(pari(empty)), list(), info = empty)
    expect_length(as.double(pari(empty)), 0)
  }
  expect_identical(as.integer(pari("List([1, 2])")), 1:2)
  expect_identical(as.integer(pari("Vecsmall([1, -2])")), c(1L, -2L))
  expect_identical(as.integer(pari("[1, 2]~")), 1:2)
})

test_that("the shape of a matrix is kept in both directions", {
  m <- pari("[1, 2, 3; 4, 5, 6]")
  expect_identical(as.integer(m), rbind(1:3, 4:6))
  expect_identical(as.double(m), rbind(1:3, 4:6) + 0)
  expect_identical(dim(as.integer(as.pari(matrix(0L, 0, 3)))), c(0L, 3L))
  # PARI has no rows to remember here
  expect_identical(dim(as.integer(as.pari(matrix(0L, 3, 0)))), c(0L, 0L))
})

test_that("R's number options and locale do not reach a conversion", {
  old <- options(OutDec = ",", scipen = -5, digits = 3)
  on.exit(options(old))
  expect_identical(via_pari(123456789012), "123456789012")
  expect_identical(as.double(pari_real(0.123456789012, 38)), 0.123456789012)
  expect_error(pari_real("0,5", 38), class = "zupari_argument_error")
})

test_that("conversions survive a collection at every allocation", {
  skip_on_cran() # slow
  on.exit(gctorture(FALSE))
  gctorture(TRUE)
  x <- as.pari(list(matrix(c(1, 2^50), 1), "1/4", 3L))
  items <- as.list(x)
  m <- as.double(items[[1]])
  y <- items[[2]] + 1L
  less <- items[[2]] < y
  n <- as.integer(items[[3]])
  e <- tryCatch(as.integer(y), error = identity)
  r <- as.double(pari_real(c("0.5", "2"), 38))
  gctorture(FALSE)
  expect_identical(m, matrix(c(1, 2^50), 1))
  expect_identical(as.character(y), "5/4")
  expect_true(less)
  expect_identical(n, 3L)
  expect_s3_class(e, "zupari_inexact_error")
  expect_identical(r, c(0.5, 2))
})

test_that("as.pari() gives the value that the same GP text has", {
  expect_gp(as.pari(7L), "7")
  expect_gp(as.pari(-7), "-7")
  expect_gp(as.pari(2^53 - 1), "2^53 - 1")
  expect_gp(as.pari(c(3, 1, 2)), "[3, 1, 2]")
  expect_gp(as.pari(integer()), "[]")
  expect_gp(as.pari(matrix(1:6, 2)), "[1, 3, 5; 2, 4, 6]")
  expect_gp(as.pari(list(1, "x", list(2L))), "[1, x, [2]]")
  expect_gp(as.pari("2^127 - 1"), "2^127 - 1")
  expect_gp(as.pari(c("x^2", "1/2")), "[x^2, 1/2]")
  expect_gp(as.pari(2)^128 + 1, "2^128 + 1")
  expect_gp(as.pari(2)^127 - 1, "2^127 - 1")
})

test_that("as.pari() returns a handle as it is", {
  x <- pari("x^2 + 1")
  expect_identical(as.pari(x), x)
})

test_that("as.pari() refuses what has no exact value", {
  for (bad in list(
    2^127 - 1,
    2^53,
    0.5,
    NA,
    TRUE,
    NA_real_,
    NaN,
    Inf,
    1i,
    NULL,
    sum,
    array(1:8, c(2, 2, 2)),
    factor("a"),
    Sys.Date(),
    c(1, 0.5),
    list(1, NULL),
    "",
    "for(i = 1, 2, )"
  )) {
    expect_error(as.pari(bad), class = "zupari_argument_error")
  }
  expect_error(as.pari("1/0"), class = "zupari_e_INV_error")
  e <- expect_error(as.pari(0.5), class = "zupari_argument_error")
  expect_identical(conditionCall(e), quote(as.pari(0.5)))
})
