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
- GP code cannot read or write files, start programs or read environment
  variables ([\#4](https://github.com/pedrobtz/zupari/issues/4)).
