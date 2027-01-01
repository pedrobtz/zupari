# The oracle is the b-file of each sequence, as far as published/oeis.tsv goes.

test_that("the named functions give the sequences of OEIS", {
  sequences <- read_published("oeis.tsv")
  check <- function(sequence, f) {
    row <- sequences[sequences$sequence == sequence, ]
    terms <- strsplit(row$terms, ",", fixed = TRUE)[[1]]
    n <- as.integer(row$offset) + seq_along(terms) - 1L
    ours <- vapply(n, function(i) as.character(f(i)), "")
    expect_identical(ours, terms, info = sequence)
    invisible(length(terms))
  }
  expect_gt(check("A000005", pari_numdiv), 50)
  check("A000010", pari_eulerphi)
  check("A000045", pari_fibonacci)
  check("A000203", pari_sigma)
  check("A000720", pari_primepi)
  check("A001158", function(n) pari_sigma(n, 3))
  check("A002326", function(n) pari_znorder(sprintf("Mod(2, %d)", 2L * n + 1L)))
  check("A008683", pari_moebius)
  check("A027641", function(n) pari_call("numerator", pari_bernfrac(n)))
  check("A027642", function(n) pari_call("denominator", pari_bernfrac(n)))
  # Pascal's triangle, read by rows
  rows <- lapply(0:20, function(n) as.list(pari_binomial(n)))
  check("A007318", function(i) unlist(rows, recursive = FALSE)[[i + 1L]])
  primes <- as.list(pari_primes(300))
  check("A000040", function(i) primes[[i]])
})
