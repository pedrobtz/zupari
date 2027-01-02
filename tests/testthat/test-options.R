test_that("options are read, set and put back", {
  old <- pari_options()
  on.exit(do.call(pari_options, old))
  expect_named(old, c("stack", "stack_max", "precision"))

  expect_invisible(pari_options(precision = 50))
  before <- withVisible(pari_options(precision = 60))
  expect_false(before$visible)
  expect_identical(before$value, utils::modifyList(old, list(precision = 50)))
  expect_identical(pari_options()$precision, 60)

  do.call(pari_options, old)
  expect_identical(pari_options(), old)
})

test_that("a size is bytes, or text with a decimal unit as in GP", {
  old <- pari_options()
  on.exit(do.call(pari_options, old))
  sizes <- list("600k" = 6e5, "1M" = 1e6, "3000000" = 3e6, "7m" = 7e6)
  for (text in names(sizes)) {
    pari_options(stack = text)
    expect_identical(pari_options()$stack, sizes[[text]])
    # PARI reads the same text as the same size
    expect_identical(gp("default(parisize)"), sprintf("%.0f", sizes[[text]]))
  }
  # whole pages: up to 64 kB more than asked for
  pari_options(stack_max = "4G")
  expect_gte(pari_options()$stack_max, 4e9)
  expect_lt(pari_options()$stack_max, 4e9 + 65536)
})

test_that("precision is the digits of a real number", {
  # Pi: OEIS A000796
  pi50 <- "3.1415926535897932384626433832795028841971693993751"
  local_pari_options(precision = 50)
  expect_identical(gp("Pi"), pi50)
  pari_options(precision = 20)
  expect_identical(gp("Pi"), "3.1415926535897932385") # rounded
})

test_that("handles survive a change of the stack", {
  x <- pari("[x^2 + 1/3, \"a\", 2^200]")
  text <- as.character(x)
  local_pari_options(stack = "1M", stack_max = "50M")
  expect_identical(as.character(x), text)
  pari_options(stack = "20M")
  expect_identical(as.character(x), text)
})

test_that("values that are not sizes or digits are refused", {
  before <- pari_options()
  bad <- list(
    NA,
    NA_real_,
    NaN,
    Inf,
    -1,
    0,
    9999,
    1e6 + 0.5,
    2^53 + 2,
    "64MB",
    "-1M",
    "",
    "1.5M",
    "M",
    NA_character_,
    "1e6",
    c(1e6, 2e6),
    numeric(),
    TRUE,
    list(1e6),
    "1M\n"
  )
  for (x in bad) {
    expect_error(pari_options(stack = x), class = "zupari_argument_error")
    expect_error(pari_options(stack_max = x), class = "zupari_argument_error")
  }
  for (x in list(
    0,
    -1,
    1.5,
    NA,
    Inf,
    1e9 + 1,
    .Machine$integer.max + 1,
    "38",
    c(1, 2),
    numeric(),
    TRUE
  )) {
    expect_error(pari_options(precision = x), class = "zupari_argument_error")
  }
  expect_error(
    pari_options(stack = "2M", stack_max = "1M"),
    class = "zupari_argument_error"
  )
  expect_error(pari_options(stack_max = "1M"), class = "zupari_argument_error")
  expect_identical(pari_options(), before)
})

test_that("a stack the system cannot give is lowered, with a warning", {
  old <- pari_options()
  on.exit(do.call(pari_options, old))
  said <- utils::capture.output(
    pari_options(stack_max = 2^53),
    type = "message"
  )
  skip_if(pari_options()$stack_max >= 2^53, "this system gives 8 petabytes")
  expect_match(said, "not enough memory", all = FALSE)
  expect_identical(gp("1 + 1"), "2")
})
