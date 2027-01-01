# Every routine returns list(value, error), and the error is raised here, when
# no PARI code is running. `error` is NULL or c(class, message).
reply <- function(x, call) {
  error <- x[[2L]]
  if (is.null(error)) {
    return(x[[1L]])
  }
  stop_class(error[[1L]], printable(error[[2L]]), call)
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
