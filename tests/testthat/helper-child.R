# The call that loads the package as the tests do: installed, or from its source
# under devtools.
load_call <- function() {
  path <- getNamespaceInfo("zupari", "path")
  if (exists(".__DEVTOOLS__", asNamespace("zupari"), inherits = FALSE)) {
    bquote(
      getExportedValue("pkgload", "load_all")(
        .(path),
        compile = FALSE,
        quiet = TRUE
      )
    )
  } else {
    bquote(library(zupari, lib.loc = .(dirname(path))))
  }
}

# R processes that a test may interrupt, unload or crash.
child_r <- function(script, frame = parent.frame()) {
  file <- tempfile(fileext = ".R")
  paths <- bquote(.libPaths(.(.libPaths())))
  writeLines(c(unlist(lapply(c(paths, load_call(), script), deparse))), file)
  # R.exe would only start Rterm.exe
  r <- if (.Platform$OS.type == "windows") "Rterm.exe" else "R"
  child <- processx::process$new(
    file.path(R.home("bin"), r),
    c("--no-save", "--no-restore", "--no-echo", "-f", file),
    stdout = "|",
    stderr = "2>&1"
  )
  do.call(
    "on.exit",
    list(
      bquote({
        # one that is done may still be writing what covr counted
        .(child)$wait(5000)
        .(child)$kill()
        unlink(.(file))
      }),
      add = TRUE
    ),
    envir = frame
  )
  child
}

# The next line of the child's that starts with `word`, without that word. The
# child has died, or hangs, when there is none.
child_says <- function(child, word, seconds = 120) {
  seen <- character()
  end <- Sys.time() + seconds
  repeat {
    line <- child$read_output_lines(1)
    if (length(line)) {
      if (startsWith(line, paste0(word, " "))) {
        return(substring(line, nchar(word) + 2L))
      }
      seen <- c(seen, line)
      next
    }
    left <- as.numeric(end - Sys.time(), units = "secs")
    if (left <= 0 || (!child$is_alive() && !child$is_incomplete_output())) {
      stop(
        "the child did not say \"",
        word,
        "\", but:\n",
        paste(seen, collapse = "\n")
      )
    }
    child$poll_io(as.integer(1000 * min(left, 1)))
  }
}

# Everything that takes a handle raises the error of one that holds no value.
expect_dead <- function(x) {
  uses <- list(
    print = function() print(x),
    format = function() format(x),
    as.character = function() as.character(x),
    as.double = function() as.double(x),
    as.integer = function() as.integer(x),
    as.list = function() as.list(x),
    add = function() x + 1,
    add_to = function() 1L + x,
    minus = function() -x,
    plus = function() +x,
    equal = function() x == x,
    less = function() x < 2,
    power = function() x^2,
    abs = function() abs(x),
    floor = function() floor(x),
    as.pari = function() as.pari(x),
    nested = function() as.pari(list(1, x)),
    pari_call = function() pari_call("isprime", x),
    pari_get = function() pari_get(x, "no"),
    named = function() pari_factor(x)
  )
  for (name in names(uses)) {
    err <- tryCatch(
      {
        uses[[name]]()
        NULL
      },
      error = identity
    )
    testthat::expect(
      inherits(err, "zupari_handle_error"),
      paste0(name, ": ", if (is.null(err)) "no error" else class(err)[[1L]])
    )
  }
}
