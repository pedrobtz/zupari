capture_all <- function(code) {
  err <- utils::capture.output(
    out <- utils::capture.output(code),
    type = "message"
  )
  list(out = out, err = err)
}

test_that("what GP prints goes through R, in order", {
  got <- capture_all(pari("print(\"one\"); print1(2); print([3, 4])"))
  expect_identical(got$out, c("one", "2[3, 4]"))
  expect_identical(got$err, character())
  # nothing is left for the next call
  expect_identical(capture_all(invisible(pari("1")))$out, character())
})

test_that("GP warnings go to the error stream", {
  got <- capture_all(pari("warning(\"careful\")"))
  expect_match(got$err, "careful", all = FALSE)
  expect_identical(got$out, character())
})

test_that("output before an error is not lost", {
  got <- capture_all(try(pari("print(\"before\"); 1/0"), silent = TRUE))
  expect_identical(got$out, "before")
})

test_that("output that is not ASCII, or looks like a format, arrives unchanged", {
  got <- capture_all(pari("print(\"100%s %d \u00e9\u4e2d\")"))
  expect_identical(enc2utf8(got$out), "100%s %d \u00e9\u4e2d")
  long <- capture_all(pari("print(2^40000)"))
  expect_identical(long$out, gp("2^40000"))
})

test_that("line wrapping in GP keeps the output", {
  on.exit(pari("default(linewrap, 0)"))
  got <- capture_all(pari("default(linewrap, 10); print(10^19)"))
  expect_identical(got$out, c("1000000000", "0000000000"))
  got <- capture_all(pari("default(linewrap, 0); print(10^19)"))
  expect_identical(got$out, paste0("1", strrep("0", 19)))
})

test_that("nothing reaches the process's own stdout", {
  skip_on_cran()
  # R's console functions are replaced by sink(), so only text written past R
  # is left for the child's stdout.
  script <- tempfile(fileext = ".R")
  on.exit(unlink(script))
  writeLines(c(
    sprintf(".libPaths(%s)", paste(deparse(.libPaths()), collapse = "")),
    sprintf("loadNamespace('zupari', lib.loc = %s)",
            deparse(dirname(getNamespaceInfo("zupari", "path")))),
    "text <- textConnection('kept', 'w'); sink(text)",
    "zupari::pari('print(\"PAST-R\"); print1(1); warning(2)')",
    "sink(); close(text)",
    "stopifnot(identical(kept[1], 'PAST-R'))",
    "cat('done\\n')"
  ), script)
  skip_if(
    !file.exists(file.path(getNamespaceInfo("zupari", "path"), "Meta")),
    "the package is loaded from source, not installed"
  )
  out <- system2(file.path(R.home("bin"), "Rscript"), c("--vanilla", script),
                 stdout = TRUE, stderr = FALSE)
  expect_identical(out, "done")
})
