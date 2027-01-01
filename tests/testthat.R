# The suite as R CMD check and the coverage workflow run it. The tests of each
# file run in random order, so one that leans on another's leftovers fails.
# ZUPARI_TEST_SEED repeats an order; on CRAN the order is the written one.
#
# testthat is only in Suggests, so the file does nothing without it.

if (requireNamespace("testthat", quietly = TRUE)) {
  library(testthat)
  library(zupari)

  seed <- Sys.getenv("ZUPARI_TEST_SEED")
  seed <- if (nzchar(seed)) as.integer(seed) else sample.int(99999L, 1L)
  shuffle <- nzchar(Sys.getenv("CI")) || nzchar(Sys.getenv("NOT_CRAN"))
  if (shuffle) {
    cat("Test order seed: ", seed, " (ZUPARI_TEST_SEED repeats it)\n", sep = "")
    set.seed(seed)
  }

  test_check("zupari", shuffle = shuffle)
}
