# Get started with zupari

``` r

library(zupari)
```

R’s numbers stop being exact long before number theory gets interesting.
zupari brings the PARI library into R, so large integers, polynomials
and number fields stay exact. This page takes one integer, too large for
R to hold exactly, and tests, factors and converts it.

``` r

n <- "2^128 + 1"
```

It is text, because R would round the number before PARI sees it. Small
numbers need no quotes.

## Call the common functions

The common functions of PARI have a name in R that starts with `pari_`.
They take numbers, or text in GP, PARI’s own language. This number is
not a prime, and its two factors come back in the first column, with
their exponents in the second.

``` r

pari_isprime(n)
#> 0
pari_factor(n)
#> [59649589127497217, 1; 5704689200685129054721, 1]
```

The result is a handle: the value stays in PARI. Arithmetic on a handle
is exact.

``` r

x <- as.pari(2)^128 + 1
x - 1
#> 340282366920938463463374607431768211456
```

## Call any function by name

PARI has more than a thousand functions.
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
takes the GP name of nearly any of them, and its arguments. Here are the
two primes again, as the divisors of `x` that are neither 1 nor `x`, and
the last three digits of `x`.

``` r

pari_call("divisors", x)
#> [1, 59649589127497217, 5704689200685129054721, 340282366920938463463374607431...
pari_call("lift", pari_call("Mod", x, 1000))
#> 457
```

For code that is more than one call,
[`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md) runs GP
text.

``` r

pari("sum(k = 1, 100, 1/k^2) * 1.")
#> 1.6349839001848928650771694981803237667
```

## Convert only when it is exact

[`as.character()`](https://rdrr.io/r/base/character.html) always works.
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

## Where next

The [reference index](https://pedrobtz.github.io/zupari/reference/)
lists every function.
