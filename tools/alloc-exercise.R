# What the alloc-failure workflow runs, once for every allocation it makes fail.
# Each result is checked, because a failure that is swallowed exits with 0.
# With the argument "baseline" it stops before PARI starts.
library(zupari)
loaded <- pari
if (identical(commandArgs(TRUE), "baseline")) {
  quit(save = "no")
}

# Nothing is caught but the division. Sizes are numbers, because R's regular
# expressions, which read "2M", crash when an allocation of theirs fails.
pari_options(stack = 2e6, stack_max = 2e7, precision = 50)
x <- pari("v = [2^200, x^2 + 1/3, \"text\", List([1, 2])]; print(v); v")
f <- pari("factor(2^64 + 1)")
e <- tryCatch(pari("1 / 0"), zupari_e_INV_error = function(e) "inverse")
pari_options(stack_max = 4e7)
text <- as.character(x)
rm(x)
parts <- as.list((f + matrix(0, 2, 2)) * matrix(c(1, 0, 0, 1), 2))
half <- pari_real(c(0.5, 2), 38) + list(1L, 2^50)
shared <- pari_call("gcd", list(12, "18"), NULL)
field <- pari_get("quadgen(5)", "disc")
invisible(gc())
stopifnot(
  identical(
    text,
    paste0(
      "[1606938044258990275541962092341162602522202993782792835301376, ",
      "x^2 + 1/3, \"text\", List([1, 2])]"
    )
  ),
  identical(as.character(f), "[274177, 1; 67280421310721, 1]"),
  identical(e, "inverse"),
  identical(as.integer(parts[[2]]), c(1L, 1L)),
  identical(as.double(half), c(1.5, 2^50 + 2)),
  identical(as.character(shared), "6"),
  identical(as.integer(field), 5L),
  identical(as.character(pari("1 + 1")), "2")
)
