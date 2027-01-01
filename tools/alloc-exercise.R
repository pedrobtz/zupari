# What the alloc-failure workflow runs, once for every allocation it makes fail.
# Each result is checked, because a failure that is swallowed exits with 0.
# With the argument "baseline" it stops before PARI starts.
library(zupari)
loaded <- pari
if (identical(commandArgs(TRUE), "baseline")) quit(save = "no")

# PARI's errors here are the point, so nothing is caught but the division.
pari_options(stack = "2M", stack_max = "20M", precision = 50)
x <- pari("v = [2^200, x^2 + 1/3, \"text\", List([1, 2])]; print(v); v")
f <- pari("factor(2^64 + 1)")
e <- tryCatch(pari("1 / 0"), zupari_e_INV_error = function(e) "inverse")
pari_options(stack_max = "40M")
text <- as.character(x)
rm(x)
invisible(gc())
stopifnot(
  identical(text, paste0(
    "[1606938044258990275541962092341162602522202993782792835301376, ",
    "x^2 + 1/3, \"text\", List([1, 2])]"
  )),
  identical(as.character(f), "[274177, 1; 67280421310721, 1]"),
  identical(e, "inverse"),
  identical(as.character(pari("1 + 1")), "2")
)
