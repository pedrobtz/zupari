# The value of a GP expression, in full.
gp <- function(text) as.character(pari(text))

# Every test shares one PARI, so options set in a test are put back after it.
local_pari_options <- function(..., frame = parent.frame()) {
  old <- pari_options(...)
  do.call(
    "on.exit",
    list(bquote(do.call(pari_options, .(old))), add = TRUE),
    envir = frame
  )
}
