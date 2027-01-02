# GP text can compute and nothing else. Each test has a marker file: its
# contents must not come back, or it must not change, or it must not appear.

test_that("no GP function reads a file", {
  secret <- tempfile(fileext = ".gp")
  writeLines("\"SECRET-4711\"", secret)
  on.exit(unlink(secret))
  path <- normalizePath(secret, "/")
  reads <- c(
    "read(\"%s\")",
    "readvec(\"%s\")",
    "readstr(\"%s\")",
    "fileopen(\"%s\")",
    "fileopen(\"%s\", \"r\")",
    "filereadstr(fileopen(\"%s\"))",
    "fileread(fileopen(\"%s\"))",
    "\\r %s",
    "iferr(read(\"%s\"), E, error(E))",
    "default(path, \"/\"); read(\"%s\")"
  )
  for (code in sprintf(reads, path)) {
    printed <- utils::capture.output(
      e <- tryCatch(pari(code), error = identity)
    )
    expect_s3_class(e, "zupari_e_ARCH_error")
    expect_no_match(c(conditionMessage(e), printed), "4711")
  }
  # a file it cannot open looks the same: no one learns which names exist
  there <- tryCatch(
    pari(sprintf("read(\"%s\")", path)),
    error = conditionMessage
  )
  gone <- tryCatch(pari("read(\"/no/such\")"), error = conditionMessage)
  expect_identical(there, gone)
})

test_that("reading a PARI binary file is refused too", {
  binary <- tempfile()
  on.exit(unlink(binary))
  writeBin(c(charToRaw("\003\007\003PARI-binary"), as.raw(0:20)), binary)
  code <- sprintf("read(\"%s\")", normalizePath(binary, "/"))
  expect_error(pari(code), class = "zupari_e_ARCH_error")
})

test_that("no GP function makes, changes or removes a file", {
  dir <- tempfile("secure")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  old <- setwd(dir)
  on.exit(setwd(old), add = TRUE, after = FALSE)
  writeLines("KEEP", "kept")
  writes <- c(
    "write(\"%s\", 1)",
    "write1(\"%s\", 1)",
    "writetex(\"%s\", 1)",
    "writebin(\"%s\", 1)",
    "writebin(\"%s\")",
    "fileopen(\"%s\", \"w\")",
    "fileopen(\"%s\", \"a\")",
    "filewrite(fileopen(\"%s\", \"w\"), \"x\")",
    "\\l %s",
    "default(logfile, \"%s\"); default(log, 1)",
    "default(psfile, \"%s\"); psplothraw([1, 2], [1, 2])"
  )
  for (name in c("made", "kept")) {
    for (code in sprintf(writes, name)) {
      expect_error(pari(code), class = "zupari_error", info = code)
    }
  }
  # the default names: pari.log and pari.ps
  for (code in c(
    "default(log, 1)",
    "default(log, 3)",
    "\\l",
    "psplothraw([1, 2], [1, 2])",
    "psploth(x = 0, 1, x)",
    "plothraw([1, 2], [1, 2])",
    "ploth(x = 0, 1, x)"
  )) {
    utils::capture.output(
      expect_error(pari(code), class = "zupari_error", info = code)
    )
  }
  expect_identical(list.files(all.files = TRUE, no.. = TRUE), "kept")
  expect_identical(readLines("kept"), "KEEP")
  expect_identical(gp("default(log)"), "0")
})

test_that("exporting a plot returns text and makes no file", {
  dir <- tempfile("secure")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  old <- setwd(dir)
  on.exit(setwd(old), add = TRUE, after = FALSE)
  svg <- gp("plothrawexport(\"svg\", [1, 2], [1, 2])")
  expect_match(svg, "<svg", fixed = TRUE)
  expect_error(
    pari("write(\"p.svg\", plothrawexport(\"svg\", [1, 2], [1, 2]))"),
    class = "zupari_e_ARCH_error"
  )
  expect_identical(list.files(all.files = TRUE, no.. = TRUE), character())
})

test_that("a home directory or a variable in a path is not expanded", {
  on.exit(pari("default(path, \".\"); default(datadir, \"\")"))
  home <- path.expand("~")
  for (what in c("path", "datadir")) {
    for (path in c("~", "~/x", "~root", "$HOME/x")) {
      code <- "default(%s, \"%s\"); default(%s)"
      # PARI warns that no variable is defined
      said <- utils::capture.output(
        shown <- gp(sprintf(code, what, path, what)),
        type = "message"
      )
      expect_no_match(c(shown, said), home, fixed = TRUE)
      if (startsWith(path, "~")) {
        expect_identical(shown, paste0("\"", path, "\""))
      }
    }
  }
})

test_that("no GP function starts a program", {
  marker <- normalizePath(tempfile("marker"), "/", mustWork = FALSE)
  run <- paste0("echo ran > ", marker)
  codes <- c(
    sprintf(
      c(
        "system(\"%s\")",
        "extern(\"%s\")",
        "externstr(\"%s\")",
        "fileextern(\"%s\")",
        "fileextern(\"%s\", \"w\")"
      ),
      run
    ),
    sprintf("default(prettyprinter, \"%s\")", run),
    sprintf("default(help, \"%s\")", run),
    "default(output, 3); 1/3; \\B",
    "default(secure, 0); system(\"true\")"
  )
  for (code in codes) {
    expect_error(pari(code), class = "zupari_error", info = code)
  }
  pari("default(output, 1)")
  expect_false(file.exists(marker))
})

test_that("no foreign code is loaded, and no alarm is set", {
  expect_error(pari("install(\"addii\", \"GG\")"), class = "zupari_error")
  expect_error(pari("alarm(1)"), class = "zupari_e_ARCH_error")
})

test_that("secure stays on", {
  expect_error(pari("default(secure, 0)"), class = "zupari_e_MISC_error")
  expect_identical(gp("default(secure)"), "1")
})

test_that("an environment variable does not come back", {
  Sys.setenv(ZUPARI_SECRET = "SECRET-4711")
  on.exit(Sys.unsetenv("ZUPARI_SECRET"))
  e <- tryCatch(pari("getenv(\"ZUPARI_SECRET\")"), error = identity)
  expect_s3_class(e, "zupari_e_ARCH_error")
  expect_no_match(conditionMessage(e), "4711")
})

test_that("input() does not wait for a console", {
  expect_error(pari("input()"), class = "zupari_e_MISC_error")
})

test_that("what is blocked as GP text is blocked by name", {
  dir <- tempfile("secure")
  dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE))
  old <- setwd(dir)
  on.exit(setwd(old), add = TRUE, after = FALSE)
  writeLines("\"SECRET-4711\"", "kept")
  Sys.setenv(ZUPARI_SECRET = "SECRET-4711")
  on.exit(Sys.unsetenv("ZUPARI_SECRET"), add = TRUE)
  run <- '"echo ran > made"'
  calls <- list(
    list("read", '"kept"'),
    list("readvec", '"kept"'),
    list("readstr", '"kept"'),
    list("read"),
    list("fileopen", '"kept"'),
    list("fileopen", '"made"', '"w"'),
    list("write", '"made"', 1),
    list("write1", '"kept"', 1),
    list("writetex", '"made"', 1),
    list("writebin", '"made"', 1),
    list("default", '"log"', 1),
    list("default", '"secure"', 0),
    list("default", '"prettyprinter"', run),
    list("system", run),
    list("extern", run),
    list("externstr", run),
    list("fileextern", run),
    list("fileextern", run, '"w"'),
    list("install", '"addii"', '"GG"'),
    list("alarm", 1),
    list("getenv", '"ZUPARI_SECRET"'),
    list("input"),
    list("psplothraw", "[1, 2]", "[1, 2]"),
    list("plothraw", "[1, 2]", "[1, 2]"),
    # by way of a function that calls another
    list("call", "system", list(run)),
    list("apply", "system", list(run)),
    list("eval", '"system(\\"echo ran > made\\")"')
  )
  for (args in calls) {
    printed <- utils::capture.output(
      e <- tryCatch(do.call(pari_call, args), error = identity)
    )
    expect_s3_class(e, "zupari_error")
    expect_no_match(c(conditionMessage(e), printed), "4711")
  }
  expect_identical(list.files(all.files = TRUE, no.. = TRUE), "kept")
  expect_identical(readLines("kept"), "\"SECRET-4711\"")
  expect_identical(gp("default(secure)"), "1")
  expect_identical(gp("default(log)"), "0")
})
