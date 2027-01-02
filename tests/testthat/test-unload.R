test_that("a handle raises an error once the package is unloaded", {
  lib <- dirname(getNamespaceInfo("zupari", "path"))
  child <- child_r(bquote({
    expect_dead <- .(expect_dead)
    x <- pari("[2^100, x]")
    x_number <- pari("7")
    evaluate <- pari
    unloadNamespace("zupari")
    uses <- list(
      print,
      format,
      as.character,
      as.double,
      as.integer,
      as.list,
      abs,
      sign,
      function(x) x + 1,
      function(x) 1 + x,
      function(x) -x,
      function(x) x == x
    )
    for (f in uses) {
      e <- tryCatch(f(x), error = identity)
      if (
        !inherits(e, "zupari_unloaded_error") || !inherits(e, "zupari_error")
      ) {
        stop(deparse(f), " gave ", class(e)[[1L]])
      }
    }
    # a function kept from before finds nothing of the package, and no native code
    stopifnot(inherits(try(evaluate("1"), silent = TRUE), "try-error"))
    cat("unloaded", is.null(getLoadedDLLs()[["zupari"]]), "\n")

    # finalizers, now and at the end, have no code of ours to run
    rm(x_number)
    invisible(gc())

    # a new start knows its own handles only
    withCallingHandlers(
      library(zupari, lib.loc = .(lib)),
      message = function(m) stop("loading again says: ", conditionMessage(m))
    )
    y <- pari("[2^100, x]")
    testthat::test_that("dead", expect_dead(x))
    cat("again", as.character(y), "\n")
  }))
  expect_identical(trimws(child_says(child, "unloaded")), "TRUE")
  expect_identical(
    trimws(child_says(child, "again")),
    "[1267650600228229401496703205376, x]"
  )
  child$wait(60000)
  expect_identical(child$get_exit_status(), 0L)
})

test_that("unloading many times leaves no finalizer behind", {
  child <- child_r(quote({
    lib <- dirname(getNamespaceInfo("zupari", "path"))
    left <- list()
    for (i in 1:10) {
      library(zupari, lib.loc = lib)
      left[[i]] <- lapply(1:20, function(j) pari(sprintf("x^%d + %d", i, j)))
      if (i %% 2) {
        left[[i]] <- NULL
      }
      detach("package:zupari")
      unloadNamespace("zupari")
      invisible(gc())
    }
    rm(left)
    invisible(gc())
    library(zupari, lib.loc = lib)
    cat("result", as.character(pari("10!")), "\n")
  }))
  expect_identical(trimws(child_says(child, "result")), "3628800")
  child$wait(60000)
  expect_identical(child$get_exit_status(), 0L)
})
