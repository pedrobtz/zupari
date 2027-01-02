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

hard <- "nextprime(10^45) * nextprime(3 * 10^45)"

test_that("a long factorisation stops, five times in one process", {
  job <- bquote(pari(.(sprintf("factor(%s)", hard))))
  expect_prompt(interrupt_each(rep(list(job), 5)))
})

test_that("iferr() does not catch an interrupt", {
  expect_prompt(interrupt_each(list(
    bquote(pari(.(sprintf("iferr(factor(%s), E, 0)", hard)))),
    bquote(pari(.(sprintf("while(1, iferr(factor(%s), E, 0))", hard)))),
    quote(pari("iferr(for(i = 1, 10^11, ), E, 0)"))
  )))
})

test_that("loops that never allocate stop", {
  # the operands are there before, so the interrupt comes in the division
  operands <- quote(a <- pari("a = 2^(8 * 10^7); b = 2^(4 * 10^7) - 1"))
  for (code in c(
    "for(i = 1, 10^11, )",
    "a \\ b",
    "primepi(10^15)",
    "qfminim(matid(20), 30, 0)"
  )) {
    job <- bquote(pari(.(code)))
    expect_prompt(interrupt_each(rep(list(job), 3), operands))
  }
})

test_that("every way into PARI can be interrupted", {
  before <- quote({
    slow <- pari(HARD)
    pari("x.slow = factor(x)")
    long <- pari("3^(10^8)")
    half <- pari("3^(5 * 10^7)")
    numbers <- pari("vector(10^4, i, i)")
  })
  before <- do.call("substitute", list(before, list(HARD = hard)))
  expect_prompt(interrupt_each(
    before = before,
    jobs = list(
      quote(pari_call("factor", slow)),
      quote(pari_factor(slow)),
      quote(pari_get(slow, "slow")),
      bquote(as.pari(.(sprintf("factor(%s)", hard)))),
      quote(again(function() pari_real(rep("0.1", 1000), 10000))),
      quote(long %/% half),
      quote(as.character(long)),
      quote(format(long)),
      quote(print(long)),
      quote(again(function() as.double(numbers))),
      quote(again(function() as.integer(numbers))),
      quote(again(function() as.list(numbers))),
      quote(again(function() pari_options(precision = 50)))
    )
  ))
})

test_that("R handles its own interrupts again after each way out of PARI", {
  job <- function(before) {
    bquote({
      .(before)
      Sys.sleep(60)
    })
  }
  expect_prompt(interrupt_each(list(
    job(quote(pari("1 + 1"))),
    job(quote(tryCatch(pari("1 / 0"), error = identity))),
    quote(Sys.sleep(60)) # the two before it ended in an interrupt
  )))
})

test_that("an interrupt does what it does in R code", {
  child <- child_r(c(
    interruptible,
    quote({
      # a calling handler sees it, and the code that is left is cleaned up
      seen <- character()
      f <- function() {
        on.exit(seen <<- c(seen, "on.exit"))
        pari("while(1, )")
      }
      tryCatch(
        withCallingHandlers(
          {
            say("running")
            f()
          },
          interrupt = function(e) seen <<- c(seen, "calling", class(e))
        ),
        error = function(e) seen <<- c(seen, "error"),
        interrupt = function(e) seen <<- c(seen, "exiting")
      )
      say("seen", seen)
      # a handler that resumes gets an error, because the value is lost
      attempt(withCallingHandlers(
        pari("while(1, )"),
        interrupt = function(e) tryInvokeRestart("resume")
      ))
      # R keeps an interrupt for later while they are suspended
      got <- tryCatch(
        tryCatch(
          suspendInterrupts({
            say("running")
            pari("for(i = 1, 10^8, )")
          }),
          error = function(e) class(e)[[1L]]
        ),
        interrupt = function(e) "interrupt"
      )
      # Unix gives PARI the signal, so the computation is lost, and R gets the
      # interrupt at its next look. Windows lets the computation end.
      later <- tryCatch(
        {
          Sys.sleep(5)
          "nothing"
        },
        interrupt = function(e) "interrupt"
      )
      say("result", intersect(c(got, later), "interrupt"))
    })
  ))
  stop_it <- function() {
    child_says(child, "running")
    Sys.sleep(0.3)
    interrupt(child)
  }
  stop_it()
  expect_identical(
    strsplit(trimws(child_says(child, "seen")), " ")[[1]],
    c("calling", "interrupt", "condition", "on.exit", "exiting")
  )
  stop_it()
  expect_identical(
    trimws(child_says(child, "result")),
    "zupari_interrupt_error"
  )
  stop_it()
  expect_identical(trimws(child_says(child, "result")), "interrupt")
})
