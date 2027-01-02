# Every native routine returns list(value, error), and the error is raised here,
# when no PARI code is running. `error` is NULL or c(class, message).
reply <- function(x, call) {
  error <- x[[2L]]
  if (is.null(error)) {
    return(x[[1L]])
  }
  if (error[[1L]] == "zupari_interrupt_error") {
    raise_interrupt()
  }
  stop_class(error[[1L]], printable(error[[2L]]), call)
}

# A handle can outlive the package, and so do the S3 methods, which R does not
# unregister. It empties the namespace that they work with, so each is replaced
# by one that stands alone. Loading zupari again brings the methods back.
.onUnload <- function(libpath) {
  if (!.Call(zupari_stop)) {
    stop("PARI is running")
  }
  gone <- function(...) {
    stop(structure(
      class = c("zupari_unloaded_error", "zupari_error", "error", "condition"),
      list(
        message = "zupari was unloaded, and this handle has lost its value",
        call = sys.call()
      )
    ))
  }
  # The name keeps R from reporting, at the next load, that zupari replaces them.
  environment(gone) <- structure(new.env(parent = baseenv()), name = "zupari")
  for (generic in getNamespaceInfo("zupari", "S3methods")[, 1L]) {
    registerS3method(generic, "zupari_gen", gone, envir = baseenv())
  }
  library.dynam.unload("zupari", libpath)
}

# Does what Ctrl-C does while R code runs: handlers for "interrupt" see it, and
# without one R returns to its prompt. It comes back only when R has interrupts
# suspended, or when a handler asks to resume, which PARI cannot do.
raise_interrupt <- function() {
  condition <- .Call(zupari_interrupt)
  if (inherits(condition, "error")) {
    stop(condition) # from setTimeLimit()
  }
  if (inherits(condition, "interrupt")) {
    withRestarts(
      {
        signalCondition(condition)
        invokeRestart("abort")
      },
      resume = function(...) NULL
    )
  }
}

stop_zupari <- function(kind, message, call) {
  stop_class(paste0("zupari_", kind, "_error"), message, call)
}

stop_class <- function(class, message, call) {
  stop(structure(
    class = c(class, "zupari_error", "error", "condition"),
    list(message = message, call = call)
  ))
}

# A GP string can hold any bytes. Show those that are not text as <ff>.
printable <- function(x) {
  if (validUTF8(x)) x else iconv(x, "UTF-8", "UTF-8", sub = "byte")
}
