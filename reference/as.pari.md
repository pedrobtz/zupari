# Convert an R value to a PARI value

Makes a handle from a number, a vector, a matrix or a list, so that PARI
does the arithmetic that follows.

## Usage

``` r
as.pari(x)
```

## Arguments

- x:

  An R value, text or a handle.

## Value

A handle of class `zupari_gen`. Other values, such as `NA`, infinities,
`TRUE`, `NULL` and objects with a class, raise an error of class
`zupari_argument_error`.

## Details

Use `as.pari()` for a value that R has, and
[`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md) to run
GP code. In `as.pari(2)^128 + 1` the calculation is R's own notation,
and PARI does it exactly.

The named functions, such as
[`pari_isprime()`](https://pedrobtz.github.io/zupari/reference/pari_isprime.md),
and
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
convert their arguments in this way already, and so do the
[operators](https://pedrobtz.github.io/zupari/reference/zupari_ops.md)
when one side is a handle. They need no `as.pari()`.

## What converts

- Integers, and whole doubles up to `2^53 - 1` in size, become integers.
  A fraction needs
  [`pari_real()`](https://pedrobtz.github.io/zupari/reference/pari_real.md),
  which asks for a precision.

- A vector of length one is a number, and any other length a row vector.

- A matrix becomes a matrix, and a list a vector of its converted
  entries.

- Text is read as a GP expression, one value for each string.

- A handle is returned as it is.

R computes an argument before PARI sees it, and rounds: in R,
`2^127 - 1` is `2^127`. So a double beyond `2^53 - 1` is an error. Write
such a number as text, or start from a small one: `as.pari(2)^127 - 1`.

## See also

[as.double()](https://pedrobtz.github.io/zupari/reference/as.double.zupari_gen.md)
and
[as.list()](https://pedrobtz.github.io/zupari/reference/as.double.zupari_gen.md)
for the way back.

## Examples

``` r
as.pari(2)^128 + 1
#> 340282366920938463463374607431768211457
as.pari(c(3, 1, 2))
#> [3, 1, 2]
as.pari(matrix(1:4, 2))^10
#> [4783807, 10458075; 6972050, 15241882]
as.pari("2^127 - 1")
#> 170141183460469231731687303715884105727
```
