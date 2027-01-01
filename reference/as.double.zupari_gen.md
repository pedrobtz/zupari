# Convert a PARI value to an R number or list

[`as.integer()`](https://rdrr.io/r/base/integer.html) and
[`as.double()`](https://rdrr.io/r/base/double.html) give R numbers that
are equal to PARI's, or raise an error. They never round.
[`as.list()`](https://rdrr.io/r/base/list.html) splits a vector or a
matrix into handles.

## Usage

``` r
# S3 method for class 'zupari_gen'
as.integer(x, ...)

# S3 method for class 'zupari_gen'
as.double(x, ...)

# S3 method for class 'zupari_gen'
as.list(x, ...)
```

## Arguments

- x:

  A handle from
  [`pari()`](https://pedrobtz.github.io/zupari/reference/pari.md).

- ...:

  Not used.

## Value

An integer vector or matrix, a double vector or matrix, or a list of
handles.

## Numbers

Integers, fractions and real numbers convert. `1/2` and `2^100` have a
double that is exactly equal; `1/3` and `2^100 + 1` do not, and raise an
error of class `zupari_inexact_error`. So does a number outside the
range of the R type. A real number is compared in full, so `pari("0.1")`
raises the error too: no double is equal to 38 digits of one tenth.

A vector or a list of PARI gives a vector, and a matrix gives a matrix.
PARI does not know how many rows a matrix without columns has, so that
one becomes 0 by 0.

Nothing else is a number here: a polynomial, a complex number, an
infinity or a value such as `Mod(2, 7)` raises an error of class
`zupari_type_error`.

A double beyond `2^53 - 1` that comes out is exact, but it is refused on
the way back in, because R may have rounded it before PARI sees it. See
[zupari_ops](https://pedrobtz.github.io/zupari/reference/zupari_ops.md).

## A rounded double, on purpose

Round in PARI first, and say how much. `floor(x * "2^54") / "2^54"` is
`x` cut to 54 binary places, which is exact as a fraction, and fits a
double while `x` is less than one half. Use fewer places for a larger
`x`.

## Lists

[`as.list()`](https://rdrr.io/r/base/list.html) gives a handle for each
entry of a vector or a list, and for each column of a matrix. Any other
value gives a list of one handle.

## Examples

``` r
as.integer(pari("10!"))
#> [1] 3628800
as.double(pari("[1/2, 2^100]"))
#> [1] 5.000000e-01 1.267651e+30
as.list(pari("factor(2^64 + 1)"))
#> [[1]]
#> [274177, 67280421310721]~
#> 
#> [[2]]
#> [1, 1]~
#> 

x <- pari("1/3")
tryCatch(
  as.double(x),
  zupari_inexact_error = function(e) conditionMessage(e)
)
#> [1] "the value is not exactly equal to any double: as.character() gives it in full"
as.double(floor(x * "2^54") / "2^54")
#> [1] 0.3333333
```
