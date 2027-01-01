# Roots of a polynomial

All complex roots of a polynomial in one variable, each as often as it
is a root.

## Usage

``` r
pari_polroots(x)
```

## Arguments

- x:

  A polynomial: text such as `"x^3 - 2"`, or a handle.

## Value

A handle of class `zupari_gen`: a column vector. Real roots come first.

## Details

The roots are not exact: they have the precision that
[`pari_options()`](https://pedrobtz.github.io/zupari/reference/pari_options.md)
sets.

## Arguments

Each argument is a handle, an R number or text, and text is read as a GP
expression. R computes an argument before PARI sees it, and rounds: in
R, `2^127 - 1` is `2^127`. So a number beyond `2^53 - 1` is an error.
Give it as text: `pari_isprime("2^127 - 1")`.

The result is what
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
gives for the same function.

## See also

[`pari_factor()`](https://pedrobtz.github.io/zupari/reference/pari_factor.md)
for exact factors.

## Examples

``` r
pari_polroots("x^3 - 2")
#> [1.2599210498948731647672106072782283506 + 0.E-38*I, -0.629960524947436582383...

old <- pari_options(precision = 19)
as.list(pari_polroots("x^2 - x - 1"))
#> [[1]]
#> -0.6180339887498948482 + 0.E-19*I
#> 
#> [[2]]
#> 1.618033988749894848 + 0.E-19*I
#> 
do.call(pari_options, old)
```
