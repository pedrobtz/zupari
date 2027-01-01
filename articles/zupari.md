# Get started with zupari

``` r

library(zupari)
```

R’s numbers stop being exact long before number theory gets interesting.
zupari brings the PARI library into R, so large integers, polynomials
and number fields stay exact. This page takes one integer, too large for
R to hold exactly, and evaluates, factors and converts it.

``` r

n <- "2^128 + 1"
```

## Evaluate an expression

[`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md)
evaluates an expression written in GP, PARI’s own language. It returns a
handle: the value stays in PARI, so nothing is printed and parsed again
between calls.

``` r

x <- pari(n)
x
#> 340282366920938463463374607431768211457
```

Arithmetic on a handle is done by PARI too, so it stays exact.

``` r

x - 1
#> 340282366920938463463374607431768211456
```

## Call any function by name

PARI has many functions, and `pari_call()` reaches all of them the same
way. Give it the function’s GP name and its arguments. A factorisation
comes back as a matrix of primes and exponents, which
[`as.list()`](https://rdrr.io/r/base/list.html) turns into a list of
columns.

``` r

pari_call("isprime", x)
f <- pari_call("factor", x)
as.list(f)
```

## Convert only when it is exact

A value leaves PARI only when you ask, and never as a rounded number.
Text always works.

``` r

as.character(x)
#> [1] "340282366920938463463374607431768211457"
```

[`as.double()`](https://rdrr.io/r/base/double.html) works for `x - 1`, a
power of two, but `x` itself does not fit a double, so it is an error.

``` r

as.double(x - 1)
#> [1] 3.402824e+38
tryCatch(
  as.double(x),
  zupari_inexact_error = function(e) conditionMessage(e)
)
#> [1] "the value is not exactly equal to any double: as.character() gives it in full"
```

## Handle errors from PARI

An error inside PARI becomes an R condition of class `zupari_error`. You
can catch it like any other, and the session carries on.

``` r

tryCatch(
  pari("(2^128 + 1) / 0"),
  zupari_error = function(e) conditionMessage(e)
)
#> [1] "impossible inverse in dvmdii: 0."
```

## Where next

The [reference index](https://pedrobtz.github.io/zupari/reference/)
lists every function.
