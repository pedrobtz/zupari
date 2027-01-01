# Real numbers with a stated precision

Makes PARI real numbers of a precision that you choose. A double with a
fraction, such as `0.1`, enters PARI only this way.

## Usage

``` r
pari_real(x, precision)
```

## Arguments

- x:

  Finite doubles or integers, or text such as `"0.1"`, `"-2"` or
  `"1.5e-30"`. An exponent has at most nine digits. A vector of length
  one gives a number, a longer one a row vector, and a matrix a matrix.

- precision:

  Decimal digits to hold: a whole number from 1 to 1e9. There is no
  default.

## Value

A handle of class `zupari_gen`. Other values of `x`, `NA` and infinities
included, raise an error of class `zupari_argument_error`.

## Details

A double is taken at its exact binary value. So `pari_real(0.1, 38)` is
not one tenth: it is the double that R writes as `0.1`, which differs
from one tenth after 17 digits. Text is read as the decimal number it
spells, so `pari_real("0.1", 38)` is one tenth to 38 digits. Use text
when you mean the decimal number, and `pari("1/10")` when you mean the
exact fraction.

PARI holds a real number in a whole number of 64-bit words, so it may
keep more digits than `precision`, and never fewer. That is always
enough for a double, which is never rounded. Printing uses the digits
that
[`pari_options()`](https://pedrobtz.github.io/zupari/reference/pari_options.md)
sets.

## See also

[`as.double.zupari_gen()`](https://pedrobtz.github.io/zupari/reference/as.double.zupari_gen.md)
for the way back.

## Examples

``` r
pari_real(0.1, 38)
#> 0.10000000000000000555111512312578270212
pari_real("0.1", 38)
#> 0.10000000000000000000000000000000000000

# The double comes back as it was. One tenth does not fit a double.
as.double(pari_real(0.1, 38)) == 0.1
#> [1] TRUE
tryCatch(
  as.double(pari_real("0.1", 38)),
  zupari_inexact_error = function(e) conditionMessage(e)
)
#> [1] "the value is not exactly equal to any double: as.character() gives it in full"
```
