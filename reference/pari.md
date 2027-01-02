# Evaluate a GP expression

Evaluates an expression written in GP, PARI's own language, and returns
a handle to its value. The value stays in PARI.

## Usage

``` r
pari(text)
```

## Arguments

- text:

  A GP expression: one string.

## Value

A handle of class `zupari_gen`, or `NULL`, invisibly, when the
expression has no value, like a loop. Printing a handle shows its value.
[Arithmetic](https://pedrobtz.github.io/zupari/reference/zupari_ops.md)
works on it, and
[as.double()](https://pedrobtz.github.io/zupari/reference/as.double.zupari_gen.md)
and
[as.character()](https://pedrobtz.github.io/zupari/reference/zupari_gen.md)
convert it.

## Details

Use it for GP code.
[`as.pari()`](https://pedrobtz.github.io/zupari/reference/as.pari.md)
converts an R value, and the functions such as
[`pari_factor()`](https://pedrobtz.github.io/zupari/reference/pari_factor.md)
and
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
take R values and text as they are.

PARI starts on first use. One PARI runs for the whole R session, so a
variable or a function that one expression defines is there for the
next.

The text may have several lines. Statements are separated by a semicolon
or a new line, and the value is the last one's. What the expression
prints appears in R once it has ended.

## Interrupting

Ctrl-C, or the stop button, stops a computation within about a second,
and is an ordinary interrupt in R:
[`tryCatch()`](https://rdrr.io/r/base/conditions.html) can catch it as
`interrupt`. GP's own `iferr()` cannot. The result is lost, and PARI
works normally afterwards. A handler that asks R to resume gets an error
of class `zupari_interrupt_error`, because PARI cannot go on.

## How long a handle lives

A handle does not survive the session: it is lost by
[`saveRDS()`](https://rdrr.io/r/base/readRDS.html) or in a saved
workspace, and by unloading the package. Using one raises an error of
class `zupari_handle_error`, or `zupari_unloaded_error` while the
package is not loaded. Convert it with
[`as.character()`](https://rdrr.io/r/base/character.html) first.

A forked process, as of
[`parallel::mclapply()`](https://rdrr.io/r/parallel/mclapply.html), can
use the handles of its parent and compute with them. It must convert
what it returns, because its own handles mean nothing to the parent.

## What GP code cannot do

The expression can compute, and nothing else. It cannot read or write
files, run programs, load code, or read environment variables. Trying is
an error.

## Errors

Every error has class `zupari_error`. An error raised by PARI also has a
class made from PARI's name for it: a division by zero is `e_INV` in
PARI and has class `zupari_e_INV_error`. Others are
`zupari_e_SYNTAX_error`, `zupari_e_TYPE_error`, `zupari_e_DOMAIN_error`,
`zupari_e_STACK_error` when the computation needs more than
[`pari_options()`](https://pedrobtz.github.io/zupari/reference/pari_options.md)
allows, `zupari_e_ARCH_error` for what is switched off, and
`zupari_e_MISC_error`. An argument that is not valid raises
`zupari_argument_error`. PARI works normally after an error.

## Examples

``` r
pari("2^127 - 1")
#> 170141183460469231731687303715884105727
pari("factor(2^64 + 1)")
#> [274177, 1; 67280421310721, 1]

# Definitions stay
pari("area(a, b) = a * b")
#> (a,b)->a*b
pari("area(6, 7)")
#> 42

tryCatch(
  pari("1 / 0"),
  zupari_e_INV_error = function(e) conditionMessage(e)
)
#> [1] "impossible inverse in gdiv: 0."
```
