# Each test starts R, interrupts it while PARI computes, and looks at what the
# child reports.
#
# Without an interrupt each computation runs for ten seconds at least, most of
# them for hours. The promise is one second. A busy machine can hold up one of
# several interrupts, and a loop that does not look for one holds up all, so the
# median has to be under a second and none may take ten.
promise <- 1
never <- 10

# Ctrl-C. On Unix in one call, because the time it takes counts, and processx is
# slow under gctorture.
interrupt <- function(child) {
  if (.Platform$OS.type == "windows") {
    child$interrupt()
  } else {
    tools::pskill(child$get_pid(), tools::SIGINT)
  }
}

# Runs in the child: tell the parent when to interrupt, and report.
interruptible <- quote({
  say <- function(...) {
    cat(..., "\n")
    flush(stdout())
  }
  # When the code is interrupted, or what happened in place of it.
  attempt <- function(code) {
    got <- tryCatch(
      {
        say("running")
        code
        "ended"
      },
      interrupt = function(e) {
        format(as.numeric(Sys.time()), nsmall = 3, digits = 15)
      },
      error = function(e) class(e)[[1L]]
    )
    say("result", got)
    say("next", as.character(pari("factor(2^64 + 1)")))
  }
  # No result of its own is long enough, so again and again
  again <- function(f) {
    repeat {
      f()
    }
  }
})

# The seconds from each interrupt to the handler in the child.
interrupt_each <- function(jobs, before = NULL) {
  attempts <- lapply(jobs, function(job) bquote(attempt(.(job))))
  child <- child_r(c(
    interruptible,
    before,
    attempts,
    quote(say("done", "all"))
  ))
  late <- vapply(
    jobs,
    function(job) {
      child_says(child, "running")
      Sys.sleep(0.3)
      sent <- as.numeric(Sys.time())
      interrupt(child)
      result <- child_says(child, "result")
      at <- suppressWarnings(as.numeric(result))
      testthat::expect(
        !is.na(at),
        sprintf("%s: not interrupted, but %s", deparse(job)[[1L]], result)
      )
      # 2^64 + 1 is the product of these two primes
      testthat::expect_identical(
        trimws(child_says(child, "next")),
        "[274177, 1; 67280421310721, 1]"
      )
      at - sent
    },
    0
  )
  testthat::expect_identical(trimws(child_says(child, "done")), "all")
  names(late) <- vapply(jobs, function(job) deparse(job)[[1L]], "")
  late
}

expect_prompt <- function(late) {
  shown <- paste(sprintf("%.2f s: %s", late, names(late)), collapse = "\n")
  testthat::expect(stats::median(late) < promise, paste0("too slow:\n", shown))
  testthat::expect(all(late < never), paste0("held up:\n", shown))
}

# A product of two primes that PARI takes hours to find.
hard <- "nextprime(10^45) * nextprime(3 * 10^45)"
