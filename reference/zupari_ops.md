# Arithmetic and comparison of PARI values

The operators work on handles, and on a handle with an R value. PARI
computes the result, so it is exact when the operands are.

## Usage

``` r
# S3 method for class 'zupari_gen'
Ops(e1, e2)

# S3 method for class 'zupari_gen'
Math(x, ...)
```

## Arguments

- e1, e2:

  Handles from
  [`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md), or
  one handle and one R value.

- x:

  A handle from
  [`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md).

- ...:

  Not used.

## Value

A handle, or `TRUE` or `FALSE` for a comparison.

## Details

An R value on one side is converted first, by the rule that the package
has everywhere: integers and whole doubles are exact, and a fraction is
an error. Write `x / 2` or use
[`pari_real()`](https://pedrobtz.github.io/zupari/reference/pari_real.md)
instead of `x * 0.5`.

A double beyond `2^53 - 1` in size is an error too. R computes
`2^127 - 1` before PARI sees it, and the result is `2^127`. Write such a
number as text: `x + "2^127 - 1"`, or `pari("2^127 - 1")`.

A vector becomes a row vector, a matrix a matrix, a list a vector of its
entries, and text is read as a GP expression.

## What differs from R

- `/` on integers gives an exact fraction.

- `%%` and `%/%` follow PARI: a remainder is never negative. R gives it
  the sign of the divisor, so the two differ when the divisor is
  negative. `-7 %% -3` is 2 in PARI and -1 in R. For integers
  `x == (x %/% y) * y + x %% y` in both.

- A fraction modulo an integer is the residue class in PARI: `1/3 %% 7`
  is 5, because 3 times 5 is 1 modulo 7.

- `*` and `^` on matrices are the product and the power of matrices, and
  adding a number to a matrix adds it to the diagonal. Vectors add entry
  by entry, and have no product.

- `==` and `!=` compare whole values, so the answer is one `TRUE` or
  `FALSE` also for vectors. It is the answer of GP's `==`, for which
  `Mod(1, 3) == 4` is true.

- `<`, `<=`, `>` and `>=` need real values or strings. Anything else is
  an error.

- `^` with a whole exponent is exact. With a fraction, `x^pari("1/2")`
  is a real number of the precision that
  [`pari_options()`](https://pedrobtz.github.io/zupari/reference/pari_options.md)
  sets, unless the power is exact.

[`abs()`](https://rdrr.io/r/base/MathFun.html),
[`sign()`](https://rdrr.io/r/base/sign.html),
[`floor()`](https://rdrr.io/r/base/Round.html),
[`ceiling()`](https://rdrr.io/r/base/Round.html) and
[`trunc()`](https://rdrr.io/r/base/Round.html) call the PARI function of
the same meaning. `&`, `|`, `!` and the other functions of R's
[Math](https://rdrr.io/r/base/groupGeneric.html) group raise an error of
class `zupari_argument_error`. Use
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
for them, as in `pari_call("exp", x)`.

## Examples

``` r
x <- pari("2^128 + 1")
x - 1
#> 340282366920938463463374607431768211456
x / 3
#> 340282366920938463463374607431768211457/3
x %% 1000
#> 457
x > "2^128"
#> [1] TRUE
-pari("7 / 2") + 1L
#> -5/2
floor(pari("7/2"))
#> 3
```
