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
- GP code cannot read or write files, start programs or read environment
  variables ([\#4](https://github.com/pedrobtz/zupari/issues/4)).
