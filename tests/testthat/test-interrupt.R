# The helpers, and how the time limits were chosen, are in helper-interrupt.R.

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
