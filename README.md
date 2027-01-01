
# zupari

<!-- badges: start -->
[![R-CMD-check](https://github.com/pedrobtz/zupari/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/pedrobtz/zupari/actions/workflows/R-CMD-check.yaml)
[![coverage](https://raw.githubusercontent.com/pedrobtz/zupari/gh-pages/badges/coverage.svg)](https://github.com/pedrobtz/zupari/actions/workflows/coverage.yaml)
<!-- badges: end -->

zupari brings the [PARI](https://pari.math.u-bordeaux.fr/) number theory
library to R. PARI factors integers, tests primes, and works with polynomials,
number fields, elliptic curves and L-functions, all in exact arithmetic.

**This package is at an early stage.** Everything below works. Interrupting a long
computation and using handles after a fork do not yet. The
[roadmap](https://github.com/pedrobtz/zupari/blob/main/.agents/roadmap.md) shows what
comes next.

## Use

The common functions of PARI have an R function of their own. Small numbers go in as
they are, and large ones as text, because R would round them.

``` r
library(zupari)

pari_gcd(12, 18)
#> 6
pari_isprime("2^127 - 1")
#> 1
pari_factor("2^128 + 1")
#> [59649589127497217, 1; 5704689200685129054721, 1]
```

`pari_call()` calls any of PARI's other functions by its GP name, and `pari()` runs
code in GP, PARI's own language.

``` r
pari_call("polcyclo", 12)
#> x^4 - x^2 + 1
pari("sum(k = 1, 10, k^2)")
#> 385
```

Values stay in PARI, and arithmetic on them is exact. When you ask for an R value that
would not be exact, you get an error, not a rounded number.

``` r
x <- as.pari(2)^128 + 1
(x - 1) / 3
#> 340282366920938463463374607431768211456/3
as.double(x - 1)
#> [1] 3.402824e+38
```

## Installation

The development version installs from GitHub:

``` r
# install.packages("pak")
pak::pak("pedrobtz/zupari")
```

## Licence

GPL, version 2 or later, because PARI is.
