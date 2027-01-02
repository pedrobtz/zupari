# Expected values are upstream's own, from src/test/32 of the PARI tarball: the
# file is named first. The whole of that suite is replayed without R, by
# tools/replay/run.sh.

test_that("values print as PARI's own test suite expects", {
  cases <- list(
    c("bit", "hammingweight(x^100 + 2*x + 1)", "3"),
    c(
      "bit",
      "N = 2^128+2^64+1;\n[bittest(N, i) | i<-[60..70]]",
      "[0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0]"
    ),
    c("chinese", "chinese(Mod(x,x^2+1),Mod(x,x^2-1))", "Mod(x, x^4 - 1)"),
    c(
      "chinese",
      "chinese(Mod(1,2)*x+Mod(1,2), Mod(2,3)*x^2+Mod(1,3)*x+Mod(1,3))",
      "Mod(2, 6)*x^2 + Mod(1, 6)*x + Mod(1, 6)"
    ),
    c("contfrac", "contfrac(quadgen(4*114))", "[[10], [1, 2, 10, 2, 1, 20]]"),
    c("isprime", "isprime(5368962301599408606279497323618896374219)", "1"),
    c("round", "ceil(matid(2)/3)", "[1, 0; 0, 1]")
  )
  for (case in cases) {
    expect_identical(gp(case[[2]]), case[[3]], info = case[[1]])
  }
})

test_that("the value is a handle, and a GP string keeps its quotes", {
  x <- pari("\"a\\\"b\"")
  expect_identical(class(x), "zupari_gen")
  expect_type(x, "externalptr")
  expect_identical(as.character(x), "\"a\\\"b\"")
  expect_identical(gp(as.character(x)), as.character(x))
})

test_that("an expression without a value returns NULL, invisibly", {
  expect_null(pari(""))
  expect_null(pari("\\\\ a comment"))
  expect_invisible(pari("for(i = 1, 3, )"))
  expect_visible(pari("0"))
})

test_that("definitions stay for the next expression", {
  pari("zupari_sq(n) = n^2\nzupari_v = 12")
  on.exit(pari("kill(zupari_sq); kill(zupari_v)"))
  expect_identical(gp("zupari_sq(zupari_v)"), "144")
})

test_that("text in any encoding reaches PARI as UTF-8", {
  word <- "caf\u00e9"
  # the whole text: paste0() would give UTF-8
  latin1 <- function(x) iconv(x, "UTF-8", "latin1")
  want <- "Vecsmall([99, 97, 102, 195, 169])"
  expect_identical(gp(paste0("Vecsmall(\"", word, "\")")), want)
  expect_identical(gp(latin1(paste0("Vecsmall(\"", word, "\")"))), want)
  expect_identical(
    gp(latin1(paste0("\"", word, "\""))),
    paste0("\"", word, "\"")
  )
})

test_that("a GP string that is not text is given back byte by byte", {
  x <- pari("Strchr([200, 65])")
  expect_identical(charToRaw(as.character(x)), as.raw(c(0x22, 200, 65, 0x22)))
  expect_identical(format(x), "\"<c8>A\"")
})

test_that("pari() takes one string and nothing else", {
  bad <- list(
    NA_character_,
    character(),
    c("1", "2"),
    1,
    NULL,
    quote(x),
    factor("1"),
    list("1"),
    TRUE,
    NA
  )
  for (x in bad) {
    expect_error(pari(x), class = "zupari_argument_error")
  }
  invalid <- "\"\xff\""
  Encoding(invalid) <- "UTF-8"
  expect_error(pari(invalid), class = "zupari_argument_error")
  # attributes do not matter
  expect_identical(gp(c(a = "1+1")), "2")
})

test_that("print() and format() cut to the width, as.character() does not", {
  x <- pari("10^99")
  full <- paste0("1", strrep("0", 99))
  expect_identical(as.character(x), full)
  for (width in c(99, 100, 101)) {
    want <- if (width < 100) paste0(substr(full, 1, width - 3), "...") else full
    expect_identical(format(x, width = width), want)
    withr_width <- options(width = width)
    out <- utils::capture.output(shown <- withVisible(print(x)))
    options(withr_width)
    expect_identical(out, want)
  }
  expect_false(shown$visible)
  expect_identical(shown$value, x)
  # two columns a character
  wide <- pari(paste0("\"", strrep("\u4e2d", 20), "\""))
  expect_lte(nchar(format(wide, width = 20), "width"), 20)
})

test_that("R's number options do not reach the text", {
  old <- options(OutDec = ",", scipen = -5, digits = 3)
  on.exit(options(old))
  expect_identical(gp("[123456789012, 0.5]"), {
    "[123456789012, 0.50000000000000000000000000000000000000]"
  })
})
