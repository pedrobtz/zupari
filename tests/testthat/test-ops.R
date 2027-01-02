# The oracle for an operator is the same expression as GP text.

test_that("arithmetic is what GP computes", {
  values <- c(
    "7",
    "-7",
    "3",
    "-3",
    "2^70 + 1",
    "5/3",
    "-1/2",
    "x^2 + 1",
    "Mod(3, 11)",
    "1.5",
    "[1, 2; 3, 4]"
  )
  ops <- c("+" = "+", "-" = "-", "*" = "*", "/" = "/", "%%" = "%", "%/%" = "\\")
  outcome <- function(code) {
    tryCatch(as.character(code), zupari_error = function(e) class(e)[[1]])
  }
  pairs <- expand.grid(a = values, b = values, stringsAsFactors = FALSE)
  for (op in names(ops)) {
    code <- sprintf("(%s) %s (%s)", pairs$a, ops[[op]], pairs$b)
    got <- Map(
      function(a, b) outcome(match.fun(op)(pari(a), pari(b))),
      pairs$a,
      pairs$b
    )
    want <- lapply(code, function(x) outcome(pari(x)))
    expect_identical(stats::setNames(got, code), stats::setNames(want, code))
  }
  for (a in values) {
    expect_gp(-pari(a), sprintf("-(%s)", a))
  }
  x <- pari("2^70")
  expect_identical(+x, x)
})

test_that("powers are exact", {
  # 2^200 from bc
  big <- "1606938044258990275541962092341162602522202993782792835301376"
  expect_identical(as.character(pari("2")^200), big)
  expect_identical(as.character(pari("2")^200L), big)
  expect_identical(as.character(2^pari("200")), big)
  expect_identical(as.character(pari("2")^pari("200")), big)
  expect_gp(pari("3")^-2, "1/9")
  expect_gp(pari("x + 1")^3, "(x + 1)^3")
  expect_gp(pari("[1, 2; 3, 4]")^2, "[1, 2; 3, 4]^2")
  expect_identical(as.character(pari("0")^0), "1")
  # sqrt(2): OEIS A002193
  local_pari_options(precision = 38)
  expect_identical(
    as.character(pari("2")^pari("1/2")),
    "1.4142135623730950488016887242096980786"
  )
  expect_error(pari("2")^0.5, class = "zupari_argument_error")
})

test_that("a quotient of integers is exact", {
  expect_identical(as.character(pari("6") / 4), "3/2")
  expect_identical(as.character(6L / pari("3")), "2")
  expect_error(pari("1") / 0, class = "zupari_e_INV_error")
  expect_error(pari("1") %% 0, class = "zupari_e_INV_error")
  expect_error(pari("1") %/% 0, class = "zupari_e_INV_error")
})

test_that("a remainder is never negative, and the quotient goes with it", {
  # the table of Euclidean division
  cases <- rbind(
    c(7, 3, 2, 1),
    c(-7, 3, -3, 2),
    c(7, -3, -2, 1),
    c(-7, -3, 3, 2),
    c(6, 3, 2, 0),
    c(-6, 3, -2, 0),
    c(6, -3, -2, 0),
    c(-6, -3, 2, 0)
  )
  for (i in seq_len(nrow(cases))) {
    x <- cases[i, 1]
    y <- cases[i, 2]
    expect_identical(as.double(pari(format(x)) %/% y), cases[i, 3])
    expect_identical(as.double(pari(format(x)) %% y), cases[i, 4])
    expect_identical(as.double(x %% pari(format(y))), cases[i, 4])
    # R agrees for a positive divisor
    if (y > 0) expect_identical(x %% y, cases[i, 4])
  }
  # a fraction modulo an integer is a residue class: 3 * 5 = 1 modulo 7
  expect_identical(as.double(pari("1/3") %% 7), 5)
})

test_that("an R value is converted, on either side", {
  x <- pari("10")
  expect_gp(x + 1L, "11")
  expect_gp(1 - x, "-9")
  expect_gp(2^50 + x, "2^50 + 10")
  expect_gp(x * "2^127 - 1", "10 * (2^127 - 1)")
  expect_gp(x + "y^2", "y^2 + 10")
  expect_gp(pari("[1, 2]") + c(3, 4), "[4, 6]")
  expect_gp(
    matrix(1:4, 2) * pari("[1, 2; 3, 4]"),
    "[1, 3; 2, 4] * [1, 2; 3, 4]"
  )
  expect_gp(x * pari_real(0.5, 38), "5.")
  expect_gp(pari("[[1, 2], 5]") - list(c(1, 1), 2), "[[0, 1], 3]")
})

test_that("comparisons give one plain TRUE or FALSE", {
  values <- c("-2", "0", "1/3", "3", "2^80", "2^80 + 1", "1.5")
  ops <- c("==", "!=", "<", "<=", ">", ">=")
  pairs <- expand.grid(a = values, b = values, stringsAsFactors = FALSE)
  for (op in ops) {
    code <- sprintf("(%s) %s (%s)", pairs$a, op, pairs$b)
    got <- mapply(
      function(a, b) match.fun(op)(pari(a), pari(b)),
      pairs$a,
      pairs$b
    )
    want <- vapply(code, gp, "") == "1"
    expect_identical(stats::setNames(got, code), want)
  }
  x <- pari("2^53 + 1")
  expect_false(x == "2^53") # a double cannot tell them apart
  expect_true(x > "2^53")
  expect_true(2^52 < x)
  expect_true(pari("[1, 2]") == c(1, 2))
  expect_false(pari("[1, 2]") == c(1, 3))
  expect_true(pari("[1, 2]") != c(1, 3))
  expect_true(pari("Mod(1, 3)") == 4)
  expect_true(pari("x") == "x")
  expect_error(pari("x") < 1, class = "zupari_e_TYPE2_error")
  expect_error(pari("I") >= 1, class = "zupari_e_TYPE2_error")
})

test_that("the functions with one meaning call PARI's", {
  for (a in c("-7/2", "7/2", "-3", "0", "2.5", "-2.5", "-2^80 - 1/3")) {
    x <- pari(a)
    expect_gp(abs(x), sprintf("abs(%s)", a))
    expect_gp(sign(x), sprintf("sign(%s)", a))
    expect_gp(floor(x), sprintf("floor(%s)", a))
    expect_gp(ceiling(x), sprintf("ceil(%s)", a))
    expect_gp(trunc(x), sprintf("truncate(%s)", a))
  }
  expect_identical(as.double(trunc(pari("-7/2"))), trunc(-3.5))
  expect_identical(as.double(ceiling(pari("-7/2"))), ceiling(-3.5))
  # digits that a real number does not have are not made up
  expect_error(floor(pari("1e50")), class = "zupari_e_PREC_error")
})

test_that("an operator or function without a clear meaning is refused", {
  x <- pari("4")
  for (f in list(
    sqrt,
    exp,
    round,
    signif,
    cumsum,
    log,
    gamma,
    function(x) !x,
    function(x) x & TRUE,
    function(x) 1 | x
  )) {
    expect_error(f(x), class = "zupari_argument_error")
  }
})

test_that("a rounded double is had by rounding in PARI first", {
  x <- pari("1/3")
  expect_identical(as.double(floor(x * "2^54") / "2^54"), 1 / 3)
  expect_error(as.double(x), class = "zupari_inexact_error")
})

test_that("the condition has the expression that the user wrote", {
  x <- pari("1")
  e <- tryCatch(x / 0, error = identity)
  expect_identical(conditionCall(e), quote(x / 0))
  e <- tryCatch(x + 0.5, error = identity)
  expect_identical(conditionCall(e), quote(x + 0.5))
  e <- tryCatch(-pari("\"a\""), error = identity)
  expect_s3_class(e, "zupari_e_TYPE_error")
})

test_that("a result does not depend on its operands", {
  x <- pari("[2^100, x]")
  y <- x + c(1, 1)
  text <- as.character(y)
  rm(x)
  gc()
  pari("vector(10^4, i, i^3)")
  expect_identical(as.character(y), text)
  expect_identical(text, gp("[2^100 + 1, x + 1]"))
})
