test_that("a handle keeps its value while PARI's stack is reused", {
  x <- pari("[x^3 - 1/2, \"a\", [2^300, Mod(2, 7)]; 1, 2, I]")
  text <- as.character(x)
  for (i in 1:20) {
    pari("vector(10^4, i, i^3)")
  }
  expect_error(pari("vectorsmall(10^10)"), class = "zupari_e_STACK_error")
  expect_error(pari("1/0"), class = "zupari_e_INV_error")
  expect_identical(as.character(x), text)
})

test_that("handles can be freed in any order", {
  n <- 60
  for (order in list(seq_len(n), rev(seq_len(n)), sample(n))) {
    handles <- lapply(seq_len(n), function(i) {
      pari(sprintf("[%d, x^%d + 1/3]", i, i + 1))
    })
    texts <- vapply(handles, as.character, "")
    expect_identical(texts[[7]], "[7, x^8 + 1/3]")
    for (part in split(order, rep(1:6, each = 10))) {
      handles[part] <- list(NULL)
      gc()
      pari("vector(100, i, i!)")
      left <- which(!vapply(handles, is.null, TRUE))
      expect_identical(vapply(handles[left], as.character, ""), texts[left])
    }
  }
})

test_that("a handle is independent of the variable it came from", {
  pari("zupari_l = [1, 2, 3]")
  x <- pari("zupari_l")
  pari("zupari_l[1] = 99")
  expect_identical(as.character(x), "[1, 2, 3]")
  pari("kill(zupari_l)")
  gc()
  expect_identical(as.character(x), "[1, 2, 3]")
})

test_that("every kind of PARI value survives as a handle", {
  cases <- c(
    "List([1, List([2])])",
    "Map([\"a\", 1; \"b\", 2])",
    "x -> x^2 + 1",
    "ffgen(2^3, 't)",
    "1 + O(5^3)",
    "Qfb(1, 2, 3)",
    "Vecsmall([1, 2])",
    "oo",
    "1/x + O(x^3)",
    "quadgen(5)",
    "iferr(1/0, E, E)",
    "0",
    "matrix(0, 3)"
  )
  handles <- lapply(cases, pari)
  gc()
  for (i in seq_along(cases)) {
    want <- gp(sprintf("Str(%s)", cases[[i]]))
    # Str() of a value is its text, so its GP source has one more level of quotes
    expect_identical(gp(sprintf("Str(\"\", %s)", cases[[i]])), want)
    expect_identical(
      as.character(handles[[i]]),
      gsub("\\\\(.)", "\\1", sub("^\"(.*)\"$", "\\1", want))
    )
  }
})

test_that("a handle without a value is an error, not a crash", {
  x <- pari("42")
  file <- tempfile()
  on.exit(unlink(file))
  saveRDS(x, file)
  dead <- readRDS(file)
  for (f in list(as.character, format, print)) {
    expect_error(f(dead), class = "zupari_handle_error")
  }
  expect_identical(as.character(x), "42")
  fake <- structure(1, class = "zupari_gen")
  expect_error(as.character(fake), class = "zupari_handle_error")
})

test_that("the native calls survive a collection at every allocation", {
  skip_on_cran() # slow
  on.exit(gctorture(FALSE))
  gctorture(TRUE)
  x <- pari("[2^200, \"a\"]")
  text <- as.character(x)
  said <- utils::capture.output(nothing <- pari("print(7)"))
  e <- tryCatch(pari("1/0"), error = identity)
  old <- pari_options(precision = 50)
  pi <- as.character(pari("Pi"))
  do.call(pari_options, old)
  again <- as.character(x)
  gctorture(FALSE)
  # 2^200 from bc
  expect_identical(
    text,
    "[1606938044258990275541962092341162602522202993782792835301376, \"a\"]"
  )
  expect_identical(again, text)
  expect_null(nothing)
  expect_identical(said, "7")
  expect_s3_class(e, "zupari_e_INV_error")
  expect_identical(pi, "3.1415926535897932384626433832795028841971693993751")
})
