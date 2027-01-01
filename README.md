
# zupari

<!-- badges: start -->
[![R-CMD-check](https://github.com/pedrobtz/zupari/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/pedrobtz/zupari/actions/workflows/R-CMD-check.yaml)
[![coverage](https://raw.githubusercontent.com/pedrobtz/zupari/gh-pages/badges/coverage.svg)](https://github.com/pedrobtz/zupari/actions/workflows/coverage.yaml)
<!-- badges: end -->

zupari brings the [PARI](https://pari.math.u-bordeaux.fr/) number theory
library to R. PARI factors integers, tests primes, and works with polynomials,
number fields, elliptic curves and L-functions, all in exact arithmetic.

**This package is at an early stage.** You can evaluate GP
expressions, calculate with the results and convert them to R values. Calling a GP
function by name does not work yet. The [roadmap](https://github.com/pedrobtz/zupari/blob/main/.agents/roadmap.md)
shows what comes next.

## What is planned

- PARI is compiled into the package. You install zupari and nothing else.
- You write expressions in GP, PARI's own language, or call a GP function by
  name.
- Values stay in PARI until you ask for an R value. If that value would not be
  exact, you get an error, not a rounded number.

## Use

``` r
library(zupari)

# Evaluate a GP expression
x <- pari("2^128 + 1")
pari("factor(2^128 + 1)")
as.character(x)

# Calculate with it, exactly
(x - 1) / 3

# An R number, or an error if it would not be exact
as.double(x - 1)
```

Planned, and not there yet:

``` r
# Call a GP function by name
pari_call("isprime", x)
pari_call("factor", x)
```

## Installation

The development version installs from GitHub:

``` r
# install.packages("pak")
pak::pak("pedrobtz/zupari")
```

## Licence

GPL, version 2 or later, because PARI is.
