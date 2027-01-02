# The oracle is the same call written as GP text.

test_that("one function of each signature gives what GP gives", {
  # structures that several functions need, and two plot windows
  pari("zK = bnfinit(y^2 + 23); zB = bnrinit(zK, 3)")
  pari("zE = ellinit([0, -1, 1, -10, -20]); zS3 = galoisinit(x^6 + 108)")
  pari("zA = alginit(nfinit(y^2 - 5), [-1, -1]); zM = msinit(11, 2)")
  pari("zF = mfDelta(); plotinit(1, 50, 50); plotinit(2, 50, 50)")
  on.exit(pari(
    "kill(zK); kill(zB); kill(zE); kill(zS3); kill(zA); kill(zM); kill(zF);
     plotkill(1); plotkill(2); kill(zalias); setrand(1)"
  ))
  # blocked, or in need of data that is not there: both ways must fail alike
  fails <- c(
    "alarm",
    "read",
    "system",
    "fileopen",
    "getenv",
    "fileflush",
    "filewrite",
    "install",
    "writebin",
    "kill",
    "galoisgetpol",
    "ellmodulareqn",
    "plotdraw"
  )
  calls <- read_signatures("signatures.tsv")
  for (i in seq_len(nrow(calls))) {
    name <- calls$name[[i]]
    args <- split_arguments(calls$arguments[[i]])
    text <- sprintf("%s(%s)", name, paste(args, collapse = ", "))
    args <- lapply(args, function(x) if (nzchar(x)) x)
    handles <- lapply(args, function(x) if (!is.null(x)) pari(x))
    by_text <- outcome(pari(text))
    by_name <- outcome(do.call(pari_call, c(name, args)))
    by_handle <- outcome(do.call(pari_call, c(name, handles)))
    failed <- is.character(by_text$value) &&
      startsWith(by_text$value, "zupari_")
    expect_identical(failed, name %in% fails, info = text)
    if (name == "getstack") {
      # the arguments take a part of the stack
      expect_match(c(by_name$value, by_handle$value), "^[0-9]+$")
    } else if (name == "dbg_x") {
      # it prints addresses
      expect_null(by_name$value)
      expect_match(by_name$printed, "POL", all = FALSE)
      expect_match(by_handle$printed, "POL", all = FALSE)
    } else {
      expect_identical(by_name, by_text, info = text)
      expect_identical(by_handle, by_text, info = text)
    }
  }
})

test_that("every signature of the library is tested or listed as unsupported", {
  table <- gp_functions()
  # the flags of a plot follow the codes, after a new line
  table$signature <- sub("\n.*", "", table$signature)
  called <- read_signatures("signatures.tsv")
  refused <- read_signatures("signatures-unsupported.tsv")
  listed <- rbind(called[1:2], refused[1:2])
  expect_gt(nrow(table), 1000)
  expect_identical(anyDuplicated(listed$signature), 0L)
  expect_setequal(listed$signature, unique(table$signature))
  # and each function has the signature that it stands for
  expect_identical(
    table$signature[match(listed$name, table$name)],
    listed$signature
  )
  # no function of an unsupported signature can be called, however it is called
  for (name in table$name[table$signature %in% refused$signature]) {
    for (args in list(list(), list(1, 2, 3))) {
      expect_error(
        do.call(pari_call, c(name, args)),
        class = "zupari_function_error",
        info = name
      )
    }
  }
  # its signature is one that is supported
  expect_error(pari_call("return", 1), class = "zupari_function_error")
  expect_all_true(nzchar(refused$reason))
})

test_that("R values, handles and text are the same argument", {
  expect_gp(pari_call("gcd", 12, 18L), "gcd(12, 18)")
  expect_gp(pari_call("gcd", "12", pari("18")), "gcd(12, 18)")
  expect_gp(
    pari_call("vecsort", c(3, 1, 2), NULL, 4),
    "vecsort([3, 1, 2], , 4)"
  )
  expect_gp(
    pari_call("matdet", matrix(c(1, 2, 3, 5), 2)),
    "matdet([1, 3; 2, 5])"
  )
  expect_gp(pari_call("chinese", list("Mod(2, 3)", "Mod(3, 5)")), "Mod(8, 15)")
  expect_gp(pari_call("concat", list(1, "x"), 2), "[1, x, 2]")
  expect_gp(pari_call("apply", "n -> n^2", 1:3), "[1, 4, 9]")
  # two strings are a vector of two values
  expect_gp(pari_call("vecsum", c("x", "1/2")), "x + 1/2")
})

test_that("a function that needs text takes it quoted for GP", {
  expect_gp(pari_call("Str", '"2 + 2"'), "\"2 + 2\"")
  expect_gp(pari_call("Str", "2 + 2"), "\"4\"")
  expect_gp(pari_call("strsplit", '"a-b"', '"-"'), "[\"a\", \"b\"]")
  expect_gp(
    pari_call("strprintf", '"%.3s|%d"', '"h\u00e9llo"', 5),
    "strprintf(\"%.3s|%d\", \"h\u00e9llo\", 5)"
  )
  # a name of a variable is text too, as in GP
  pari("zkill = 5")
  expect_null(pari_call("kill", '"zkill"'))
  expect_identical(gp("zkill"), "zkill")
})

test_that("NULL leaves an argument out, in the middle and at the end", {
  expect_gp(pari_call("polcoef", "x + 3*y", 1, NULL), "polcoef(x + 3*y, 1)")
  expect_gp(pari_call("contfrac", "355/113", NULL, 2), "contfrac(355/113, , 2)")
  expect_gp(pari_call("nfroots", NULL, "x^2 - 4"), "nfroots(, x^2 - 4)")
  expect_gp(pari_call("vector", 3, NULL, NULL), "vector(3)")
  expect_error(pari_call("gcd", NULL, 2), class = "zupari_argument_error")
  expect_error(pari_call("gcd", NULL), class = "zupari_argument_error")
  expect_error(pari_call("print", 1, NULL, 2), class = "zupari_argument_error")
})

test_that("real numbers have the precision of pari_options()", {
  for (precision in c(19, 38, 100)) {
    local_pari_options(precision = precision)
    expect_gp(pari_call("exp", 1), "exp(1)")
    expect_gp(pari_call("Pi"), "Pi")
    expect_gp(
      pari_call("precision", pari_call("sqrt", 2)),
      "precision(sqrt(2))"
    )
  }
  expect_gp(pari_call("taylor", "1/(1 - x)", "x"), "taylor(1/(1 - x), x)")
})

test_that("a function without a value returns NULL, invisibly", {
  expect_output(expect_invisible(pari_call("print", '"a"', 1)), "^a1$")
  expect_identical(
    utils::capture.output(expect_null(pari_call("print"))),
    utils::capture.output(pari("print()"))
  )
  # the value 0 is a value
  expect_gp(pari_call("isprime", 4), "0")
})

test_that("the number of arguments is checked at both ends", {
  expect_error(pari_call("isprime"), class = "zupari_argument_error")
  expect_gp(pari_call("isprime", 7), "1")
  expect_gp(pari_call("isprime", 7, 0), "1")
  expect_error(pari_call("isprime", 7, 0, 0), class = "zupari_argument_error")
  expect_error(pari_call("Pi", 1), class = "zupari_argument_error")
  expect_error(pari_call("strprintf"), class = "zupari_argument_error")
  expect_error(pari_call("subst", "x", "x"), class = "zupari_argument_error")
  # more than any function has
  many <- as.list(rep(1, 500))
  expect_error(
    do.call(pari_call, c("gcd", many)),
    class = "zupari_argument_error"
  )
  expect_output(
    expect_null(do.call(pari_call, c("print", many))),
    strrep("1", 50)
  )
})

test_that("an argument that gives back a second value is refused when given", {
  expect_gp(pari_call("issquare", 16), "1")
  expect_error(pari_call("issquare", 16, "n"), class = "zupari_argument_error")
  expect_error(pari_call("vector", 3, "i"), class = "zupari_argument_error")
  expect_error(pari_call("vector", 3, NULL, 1), class = "zupari_argument_error")
  expect_error(pari_call("forprimestep"), class = "zupari_function_error")
})

test_that("a name that is not a function is refused", {
  pari("zvar = 3")
  on.exit(pari("kill(zvar)"))
  for (name in c("nofunction", "zvar", "x", "zneverused", "O", "my", "local")) {
    expect_error(pari_call(name, 1), class = "zupari_function_error")
  }
  # a name, and never GP source text, an operator or a helper of PARI
  for (name in list(
    "",
    "2",
    "gcd(1,2)",
    "gcd ",
    "_+_",
    "+",
    "_.disc",
    "_parfor_worker",
    "a.b",
    "\u00e9",
    NA_character_,
    c("gcd", "lcm"),
    character(),
    1,
    NULL,
    TRUE
  )) {
    expect_error(pari_call(name, 1), class = "zupari_argument_error")
    expect_error(pari_get("5", name), class = "zupari_argument_error")
  }
})

test_that("a helper of PARI cannot be called through call() either", {
  # it does not check its arguments, and would read past the end of them
  for (name in c("_parfor_worker", "_polclass_worker")) {
    code <- sprintf("\"%s\"", name)
    expect_error(
      pari_call("call", code, "[[1, 2], 3, 4]"),
      class = "zupari_e_NOTFUNC_error"
    )
  }
  expect_gp(pari_call("call", '"gcd"', c(12, 18)), "6")
})

test_that("named arguments are refused", {
  expect_error(
    pari_call("gcd", x = 12, y = 18),
    class = "zupari_argument_error"
  )
  expect_error(pari_call("gcd", 12, y = 18), class = "zupari_argument_error")
})

test_that("values that do not convert are refused, whatever their place", {
  for (bad in list(
    NA,
    TRUE,
    FALSE,
    NA_real_,
    NaN,
    Inf,
    0.5,
    2^53,
    1i,
    sum,
    factor("a"),
    Sys.Date()
  )) {
    expect_error(pari_call("gcd", bad, 2), class = "zupari_argument_error")
    expect_error(pari_call("gcd", 2, bad), class = "zupari_argument_error")
  }
  expect_error(pari_call("isprime", 2^127 - 1), class = "zupari_argument_error")
  expect_error(pari_call("isprime", 7, TRUE), class = "zupari_argument_error")
  # text without a value, and a handle of another session
  expect_error(pari_call("gcd", "", 2), class = "zupari_argument_error")
  dead <- unserialize(serialize(pari("5"), NULL))
  expect_error(pari_call("gcd", dead, 2), class = "zupari_handle_error")
})

test_that("an error in PARI has its own class, and the next call works", {
  e <- expect_error(pari_call("znorder", "Mod(2, 4)"), class = "zupari_error")
  expect_match(class(e)[[1]], "^zupari_e_")
  expect_identical(conditionCall(e), quote(pari_call("znorder", "Mod(2, 4)")))
  expect_error(pari_call("gcd", "1/0", 2), class = "zupari_e_INV_error")
  expect_error(pari_call("polcoef", "x", "x"), class = "zupari_e_TYPE_error")
  expect_gp(pari_call("gcd", 4, 6), "2")
})

test_that("functions that GP code defined can be called", {
  pari("zf(a, b = 3) = [a, b]\nzg(a, v[..]) = [a, v]\nzh() = 42\nzp = isprime")
  on.exit(pari("kill(zf); kill(zg); kill(zp)"))
  expect_gp(pari_call("zf", 1, 2), "[1, 2]")
  expect_gp(pari_call("zf", 1), "[1, 3]")
  expect_gp(pari_call("zf", NULL, 2), "zf(, 2)")
  expect_gp(pari_call("zf"), "zf()")
  expect_error(pari_call("zf", 1, 2, 3), class = "zupari_argument_error")
  expect_gp(pari_call("zg", 1), "zg(1)")
  expect_gp(pari_call("zg", 1, 2, 3), "zg(1, 2, 3)")
  expect_error(pari_call("zg", 1, NULL, 3), class = "zupari_argument_error")
  expect_gp(pari_call("zh"), "42")
  expect_error(pari_call("zh", 1), class = "zupari_argument_error")
  expect_gp(pari_call("zp", 7), "1")
  # another name for a function of PARI
  pari("alias(zgcd, gcd)")
  on.exit(pari("kill(zgcd)"), add = TRUE)
  expect_gp(pari_call("zgcd", 12, 18), "6")
  # an argument that defines the function again
  expect_gp(pari_call("zh", "zh(a) = a + 1\n5"), "6")
  # or removes it
  expect_error(pari_call("zh", "kill(zh); 5"), class = "zupari_function_error")
})

test_that("a call never changes the value behind a handle", {
  pari("zset(~v) = v[1] = 9\nzput(~v) = listput(~v, 1)")
  on.exit(pari("kill(zset); kill(zput)"))
  v <- pari("[1, 2]")
  l <- pari("List([1, 2])")
  pari_call("zset", v)
  tryCatch(pari_call("zput", l), zupari_error = identity)
  expect_gp(v, "[1, 2]")
  expect_gp(l, "List([1, 2])")
  expect_gp(pari("my(v = [1, 2]); zset(~v); v"), "[9, 2]")
})

test_that("pari_get() gives what GP's x.name gives", {
  code <- "bnfinit(x^3 - 2)"
  field <- pari(code)
  for (name in c(
    "disc",
    "clgp",
    "zk",
    "no",
    "cyc",
    "fu",
    "reg",
    "pol",
    "sign",
    "r1"
  )) {
    expect_gp(pari_get(field, name), sprintf("%s.%s", code, name))
  }
  curve <- pari("ellinit([0, -1, 1, -10, -20])")
  for (name in c("a2", "a4", "disc", "j")) {
    expect_gp(
      pari_get(curve, name),
      sprintf("ellinit([0, -1, 1, -10, -20]).%s", name)
    )
  }
  # text, and a value that is not a structure
  expect_gp(pari_get("quadgen(5)", "disc"), "5")
  expect_error(pari_get(5, "disc"), class = "zupari_e_TYPE_error")
  # a name that no member has; functions and members do not mix
  expect_error(pari_get(field, "nomember"), class = "zupari_function_error")
  expect_error(pari_get(field, "isprime"), class = "zupari_function_error")
  expect_error(pari_call("clgp", field), class = "zupari_function_error")
  # a member that GP code defined
  pari("x.zdouble = 2 * x")
  expect_gp(pari_get(21, "zdouble"), "42")
})

test_that("a call survives a collection at every allocation", {
  skip_on_cran() # slow
  on.exit(gctorture(FALSE))
  gctorture(TRUE)
  x <- pari_call("factor", "x^2 - 1", NULL)
  e <- tryCatch(pari_call("nofunction", x), error = identity)
  n <- pari_get("quadgen(5)", "disc")
  gctorture(FALSE)
  expect_gp(x, "[x - 1, 1; x + 1, 1]")
  expect_s3_class(e, "zupari_function_error")
  expect_gp(n, "5")
})
