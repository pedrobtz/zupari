# The oracle for the class is GP itself: errname() of the error iferr() catches.

test_that("each PARI error has the class of its PARI name", {
  cases <- c(
    "1 / 0",
    "hammingweight(I)",
    "contfrac(1, [], -1)",
    "error(\"mine\")",
    "[1, 2][3]",
    "rnfinit(nfinit(x), y^2 - 2)",
    "polroots(Pol(0))",
    "exp(10^30)",
    "system(\"true\")",
    "nosuchfunction(1)",
    "[1,2] + [1,2,3]",
    "sqrt(Mod(3, 7))",
    "fileclose(3)",
    "nfinit(x^2)",
    "polrootsmod(x^2, 6)",
    "gcd(1.5, Mod(1, 3))",
    "vectorsmall(10^10)"
  )
  seen <- character()
  for (case in cases) {
    name <- gp(paste0("iferr(", case, ", E, errname(E))"))
    name <- gsub("\"", "", name)
    e <- tryCatch(pari(case), error = identity)
    expect_identical(
      class(e),
      c(
        paste0("zupari_", name, "_error"),
        "zupari_error",
        "error",
        "condition"
      ),
      info = case
    )
    expect_true(nzchar(conditionMessage(e)), info = case)
    expect_identical(gp("2^10"), "1024", info = case)
    seen <- c(seen, name)
  }
  expect_gte(length(unique(seen)), 15L)
})

test_that("a syntax error says where it is", {
  e <- tryCatch(pari("1 + *2"), zupari_e_SYNTAX_error = identity)
  expect_match(conditionMessage(e), "*2", fixed = TRUE)
  # the place is cut to 40 bytes, not inside a character
  e <- tryCatch(
    pari(paste0("1 * * \"", strrep("\u4e2d", 30), "\"")),
    zupari_e_SYNTAX_error = identity
  )
  expect_true(validUTF8(conditionMessage(e)))
  expect_match(conditionMessage(e), "\u4e2d\"$")
})

test_that("the condition has the call that the user made", {
  f <- function(y) pari(y)
  e <- tryCatch(f("1/0"), error = identity)
  expect_identical(conditionCall(e), quote(pari(y)))
  e <- tryCatch(pari_options(stack = -1), error = identity)
  expect_identical(conditionCall(e), quote(pari_options(stack = -1)))
})

test_that("an error that GP catches is not one in R", {
  expect_identical(gp("iferr(1/0, E, 42)"), "42")
})

test_that("an error leaves no variable or definition half done", {
  expect_error(pari("zupari_u = 1/0"), class = "zupari_e_INV_error")
  expect_identical(gp("zupari_u"), "zupari_u")
})

test_that("code that resizes PARI's stack is abandoned, with its own class", {
  old <- pari_options()
  on.exit(do.call(pari_options, old))
  expect_error(
    pari("default(parisize, \"9M\"); 1"),
    class = "zupari_resized_error"
  )
  expect_identical(pari_options()$stack, 9e6)
  expect_identical(gp("1 + 1"), "2")
})

test_that("a breakpoint in GP code is an error, not a prompt", {
  utils::capture.output(
    expect_error(pari("breakpoint()"), class = "zupari_e_MISC_error"),
    type = "message"
  )
})
