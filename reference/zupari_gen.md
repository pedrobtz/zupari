# The value behind a handle, as text

[`as.character()`](https://rdrr.io/r/base/character.html) gives a value
in full, as PARI writes it.
[`format()`](https://rdrr.io/r/base/format.html) and
[`print()`](https://rdrr.io/r/base/print.html) cut that text to one line
of the console.

## Usage

``` r
# S3 method for class 'zupari_gen'
as.character(x, ...)

# S3 method for class 'zupari_gen'
format(x, width = getOption("width"), ...)

# S3 method for class 'zupari_gen'
print(x, ...)
```

## Arguments

- x:

  A handle from
  [`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md).

- ...:

  Not used, except by [`print()`](https://rdrr.io/r/base/print.html),
  which passes it to [`format()`](https://rdrr.io/r/base/format.html).

- width:

  The most columns to fill. Text that is longer ends in `...`.

## Value

[`as.character()`](https://rdrr.io/r/base/character.html) and
[`format()`](https://rdrr.io/r/base/format.html) return one string.
[`print()`](https://rdrr.io/r/base/print.html) returns `x`, invisibly.
All raise an error of class `zupari_handle_error` for a handle from
another session, or from before the package was unloaded.

## Details

The text is GP source text: a GP string keeps its quotes. An exact value
read back with
[`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md) is equal
to the first. A real number is written with the digits that
[`pari_options()`](https://pedrobtz.github.io/zupari/reference/pari_options.md)
sets as `precision`, so it may lose some.

## Examples

``` r
x <- pari("100!")
x
#> 93326215443944152681699238856266700490715968264381621468592963895217599993229...
as.character(x)
#> [1] "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000"
format(x, width = 20)
#> [1] "93326215443944152..."
```
