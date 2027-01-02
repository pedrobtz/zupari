test_that("a handle read from a file raises its error for every use", {
  x <- pari("2^127 - 1")
  file <- tempfile()
  on.exit(unlink(file))
  saveRDS(list(x, pari("[1, 2; 3, 4]")), file)
  read <- readRDS(file)
  expect_dead(read[[1]])
  expect_dead(read[[2]])
  # 2^127 - 1 from bc
  expect_identical(as.character(x), "170141183460469231731687303715884105727")
})

test_that("a saved handle does not take others with it", {
  x <- pari("1")
  one <- length(serialize(x, NULL))
  others <- lapply(1:200, function(i) pari("2"))
  expect_identical(length(serialize(x, NULL)), one)
  expect_lt(one, 1000)
})

test_that("a handle of an old workspace is an error in a new process", {
  file <- tempfile(fileext = ".RData")
  on.exit(unlink(file))
  child <- child_r(bquote({
    saved <- pari("factor(2^64 + 1)")
    save.image(.(file))
    cat("saved it\n")
  }))
  expect_identical(child_says(child, "saved"), "it")
  child$wait(60000)

  child <- child_r(bquote({
    expect_dead <- .(expect_dead)
    load(.(file))
    testthat::test_that("dead", expect_dead(saved))
    rm(saved)
    invisible(gc())
    cat("alive", as.character(pari("2^10")), "\n")
  }))
  expect_identical(trimws(child_says(child, "alive")), "1024")
  child$wait(60000)
  expect_identical(child$get_exit_status(), 0L)
})
