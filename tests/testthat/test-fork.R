test_that("a forked child computes what the parent does", {
  skip_on_os("windows") # there is no fork()
  x <- pari("nextprime(10^20) * nextprime(10^21)")
  work <- list(
    function() as.character(x),
    function() as.character(pari_factor(x)),
    function() as.character(pari("bnfinit(y^2 + 23).no")),
    function() tryCatch(pari("1 / 0"), error = function(e) class(e)[[1L]]),
    function() as.double(pari_call("gcd", 12, 18)),
    function() {
      # what a child frees and stops is its own
      rm(x, inherits = TRUE)
      gc()
      as.character(pari("vector(5, i, i!)"))
    }
  )
  here <- lapply(work[1:5], function(f) f())
  # mc.cleanup would end a child that is about to exit with SIGTERM. valgrind
  # then calls memory of the C library lost.
  there <- parallel::mclapply(
    work,
    function(f) f(),
    mc.cores = 2,
    mc.cleanup = FALSE
  )
  expect_identical(there[1:5], here)
  expect_identical(there[[6]], "[1, 2, 6, 24, 120]")
  expect_identical(as.character(x), here[[1]])
  expect_identical(as.character(pari_factor(x)), here[[2]])
})

test_that("a child that ends like R does leaves the parent's values alone", {
  skip_on_os("windows") # there is no fork()
  # quit() in the child runs the finalizers of every handle
  child <- child_r(quote({
    x <- lapply(1:50, function(i) pari(sprintf("[%d, x^%d]", i, i)))
    pari("v = 7")
    job <- parallel::mcparallel({
      unloadNamespace("zupari")
      quit("no", status = 0)
    })
    invisible(suppressWarnings(parallel::mccollect(job)))
    for (i in 2:50) {
      stopifnot(identical(as.character(x[[i]]), sprintf("[%d, x^%d]", i, i)))
    }
    cat("parent", as.character(pari("v + factor(2^64 + 1)[1, 1]")), "\n")
  }))
  expect_identical(trimws(child_says(child, "parent")), "274184")
  child$wait(60000)
  expect_identical(child$get_exit_status(), 0L)
})
