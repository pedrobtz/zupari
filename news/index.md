# Changelog

## zupari 0.0.0.9000

- Package set up under the GPL (version 2 or later).
- PARI 2.19.1 is compiled into the package. Installing it takes a C
  compiler and no other software.
  [`pari_version()`](https://pedrobtz.github.io/zupari/reference/pari_version.md)
  returns the version of the library
  ([\#3](https://github.com/pedrobtz/zupari/issues/3)).
- [`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md)
  evaluates a GP expression and returns a handle.
  [`print()`](https://rdrr.io/r/base/print.html) shows it cut to the
  console width, and
  [`as.character()`](https://rdrr.io/r/base/character.html) gives its
  whole text ([\#4](https://github.com/pedrobtz/zupari/issues/4)).
- 21 common functions of PARI have an R function with named arguments
  and a help page:
  [`pari_gcd()`](https://pedrobtz.github.io/zupari/reference/pari_gcd.md),
  [`pari_lcm()`](https://pedrobtz.github.io/zupari/reference/pari_gcd.md),
  [`pari_divisors()`](https://pedrobtz.github.io/zupari/reference/pari_gcd.md),
  [`pari_numdiv()`](https://pedrobtz.github.io/zupari/reference/pari_gcd.md),
  [`pari_sigma()`](https://pedrobtz.github.io/zupari/reference/pari_gcd.md),
  [`pari_factor()`](https://pedrobtz.github.io/zupari/reference/pari_factor.md),
  [`pari_isprime()`](https://pedrobtz.github.io/zupari/reference/pari_isprime.md),
  [`pari_nextprime()`](https://pedrobtz.github.io/zupari/reference/pari_isprime.md),
  [`pari_precprime()`](https://pedrobtz.github.io/zupari/reference/pari_isprime.md),
  [`pari_primes()`](https://pedrobtz.github.io/zupari/reference/pari_isprime.md),
  [`pari_primepi()`](https://pedrobtz.github.io/zupari/reference/pari_isprime.md),
  [`pari_eulerphi()`](https://pedrobtz.github.io/zupari/reference/pari_eulerphi.md),
  [`pari_moebius()`](https://pedrobtz.github.io/zupari/reference/pari_eulerphi.md),
  [`pari_znorder()`](https://pedrobtz.github.io/zupari/reference/pari_eulerphi.md),
  [`pari_binomial()`](https://pedrobtz.github.io/zupari/reference/pari_binomial.md),
  [`pari_fibonacci()`](https://pedrobtz.github.io/zupari/reference/pari_binomial.md),
  [`pari_bernfrac()`](https://pedrobtz.github.io/zupari/reference/pari_binomial.md),
  [`pari_zeta()`](https://pedrobtz.github.io/zupari/reference/pari_zeta.md),
  [`pari_polroots()`](https://pedrobtz.github.io/zupari/reference/pari_polroots.md),
  [`pari_bnfinit()`](https://pedrobtz.github.io/zupari/reference/pari_bnfinit.md)
  and
  [`pari_ellinit()`](https://pedrobtz.github.io/zupari/reference/pari_ellinit.md)
  ([\#6](https://github.com/pedrobtz/zupari/issues/6)).
- [`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
  calls any GP function by name, also one that GP code defined, with R
  values, handles or text. `NULL` leaves an argument out.
  [`pari_get()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
  reads a part of a structure, such as the class group of a number field
  ([\#6](https://github.com/pedrobtz/zupari/issues/6)).
- [`as.pari()`](https://pedrobtz.github.io/zupari/reference/as.pari.md)
  converts an R value to a PARI value
  ([\#6](https://github.com/pedrobtz/zupari/issues/6)).
- [`pari_options()`](https://pedrobtz.github.io/zupari/reference/pari_options.md)
  sets the size of PARI’s stack, its limit and the precision of real
  numbers ([\#4](https://github.com/pedrobtz/zupari/issues/4)).
- An error in PARI is an R condition of class `zupari_error`, with a
  subclass named after PARI’s own name for it, such as
  `zupari_e_INV_error`
  ([\#4](https://github.com/pedrobtz/zupari/issues/4)).
- Arithmetic, comparison,
  [`abs()`](https://rdrr.io/r/base/MathFun.html),
  [`sign()`](https://rdrr.io/r/base/sign.html),
  [`floor()`](https://rdrr.io/r/base/Round.html),
  [`ceiling()`](https://rdrr.io/r/base/Round.html) and
  [`trunc()`](https://rdrr.io/r/base/Round.html) work on handles, and on
  a handle with an R number. PARI computes the result, so `/` gives an
  exact fraction. A double beyond `2^53 - 1` is an error, because R may
  have rounded it: give the number as text
  ([\#5](https://github.com/pedrobtz/zupari/issues/5)).
- [`as.integer()`](https://rdrr.io/r/base/integer.html),
  [`as.double()`](https://rdrr.io/r/base/double.html) and
  [`as.list()`](https://rdrr.io/r/base/list.html) convert a handle to R
  values. A number that the R type cannot hold exactly raises
  `zupari_inexact_error`
  ([\#5](https://github.com/pedrobtz/zupari/issues/5)).
- [`pari_real()`](https://pedrobtz.github.io/zupari/reference/pari_real.md)
  makes a real number from a double or a decimal text, at a precision
  that you choose ([\#5](https://github.com/pedrobtz/zupari/issues/5)).
- Ctrl-C stops a computation, on every platform, and is an ordinary
  interrupt in R. GP’s `iferr()` does not catch it, and the next call
  works ([\#7](https://github.com/pedrobtz/zupari/issues/7)).
- A handle that was saved, or that is older than the last time the
  package was loaded, raises `zupari_handle_error` for every use. While
  the package is unloaded, it raises `zupari_unloaded_error`. A forked
  process can use its parent’s handles
  ([\#7](https://github.com/pedrobtz/zupari/issues/7)).
- GP code cannot read or write files, start programs or read environment
  variables ([\#4](https://github.com/pedrobtz/zupari/issues/4)).
