# A PARI vector of small integers of length n takes n + 1 words.

test_that("stack_max is the limit, to the byte", {
  local_pari_options(stack = 5e5, stack_max = 2^22)
  works <- function(n) {
    tryCatch(
      {
        pari(sprintf("#vectorsmall(%.0f)", n))
        TRUE
      },
      zupari_e_STACK_error = function(e) FALSE
    )
  }
  largest <- function() {
    low <- 1
    high <- 2^20
    while (high - low > 1) {
      n <- floor((low + high) / 2)
      if (works(n)) low <- n else high <- n
    }
    low
  }
  first <- largest()
  expect_lt(first * 8, 2^22)
  expect_gt(first * 8, 2^22 - 2000)

  # 65536 is a whole number of pages on every platform
  pari_options(stack_max = 2^22 + 65536)
  expect_true(works(first + 65536 / 8 - 1))
  expect_true(works(first + 65536 / 8))
  expect_false(works(first + 65536 / 8 + 1))
  expect_identical(gp("1 + 1"), "2")
})

test_that("the error names the limit and the way to raise it", {
  local_pari_options(stack_max = 2^23)
  e <- tryCatch(pari("vectorsmall(10^7)"), zupari_e_STACK_error = identity)
  expect_match(conditionMessage(e), "8388608", fixed = TRUE)
  expect_match(conditionMessage(e), "pari_options(stack_max", fixed = TRUE)
  pari_options(stack_max = "100M")
  expect_identical(gp("#vectorsmall(10^7)"), "10000000")
})

test_that("endless recursion in GP is an error", {
  pari("zupari_f(n) = 1 + zupari_f(n + 1)")
  on.exit(pari("kill(zupari_f)"))
  expect_error(pari("zupari_f(1)"), class = "zupari_e_MISC_error")
  expect_identical(gp("1 + 1"), "2")
})

test_that("it is an error from deep inside R calls too", {
  pari("zupari_f(n) = 1 + zupari_f(n + 1)")
  # do.call() recurses in C, so this fills the C stack to R's own limit
  seen <- character()
  dig <- function() {
    got <- tryCatch(
      {
        pari("zupari_f(1)")
        "a value"
      },
      error = function(e) class(e)[[1]]
    )
    seen <<- c(seen, got)
    lapply(1, function(i) do.call(dig, list()))
  }
  old <- options(expressions = 5e5)
  on.exit({
    options(old)
    pari("kill(zupari_f)")
  })
  # not expect_error(): its handler runs before the stack is given back
  end <- tryCatch(dig(), error = function(e) "R's own limit")
  expect_identical(end, "R's own limit")
  # the last ones may be R's own error, for its own calls
  expect_gt(length(seen), 50)
  pari_only <- utils::head(seen, -3)
  expect_identical(unique(pari_only), "zupari_e_MISC_error")
  expect_identical(gp("1 + 1"), "2")
})

test_that("a value or an expression nested too deeply is an error", {
  on.exit(pari("kill(zupari_w)"))
  deep <- "zupari_w = [t]; for(i = 1, 24, zupari_w = subst(zupari_w, t, zupari_w))"
  expect_error(pari(deep), class = "zupari_e_MISC_error")
  # R has 8 MB of C stack on Unix and 64 MB on Windows, and a level takes about
  # 600 bytes: 1e5 levels are a value there
  long <- paste(rep("1", 1e6), collapse = "+")
  expect_error(pari(long), class = "zupari_e_MISC_error")
  expect_error(pari(strrep("[", 1e5)), class = "zupari_error")
  expect_identical(gp("1 + 1"), "2")
})
