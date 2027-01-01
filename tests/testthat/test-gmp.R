# gmp is another library with the same numbers. It is on CRAN, so every CI leg
# that installs the suggested packages runs these.

test_that("large integers agree with gmp", {
  skip_if_not_installed("gmp")
  local_seed(7)
  digits <- function(n) {
    paste0(c(sample(1:9, 1), sample(0:9, n - 1, replace = TRUE)), collapse = "")
  }
  for (i in 1:25) {
    a <- paste0(if (i %% 2) "-", digits(sample(1:120, 1)))
    b <- digits(sample(1:60, 1))
    pa <- pari(a)
    pb <- pari(b)
    ga <- gmp::as.bigz(a)
    gb <- gmp::as.bigz(b)
    expect_identical(as.character(pa + pb), as.character(ga + gb))
    expect_identical(as.character(pa - pb), as.character(ga - gb))
    expect_identical(as.character(pa * pb), as.character(ga * gb))
    expect_identical(as.character(pa^5L), as.character(ga^5))
    expect_identical(as.character(pa %/% pb), as.character(ga %/% gb))
    expect_identical(as.character(pa %% pb), as.character(ga %% gb))
    expect_identical(as.character(pa / pb), as.character(gmp::as.bigq(ga, gb)))
    expect_identical(pa < pb, ga < gb)
  }
})

test_that("whole doubles arrive as gmp reads them", {
  skip_if_not_installed("gmp")
  local_seed(8)
  x <- trunc(stats::runif(300, -1, 1) * 2^sample(1:53, 300, TRUE))
  x <- x[x != 0]
  expect_identical(
    vapply(as.list(to_pari(x)), as.character, ""),
    as.character(gmp::as.bigz(x))
  )
})
