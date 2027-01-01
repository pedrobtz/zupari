# Version of the PARI library

The version of PARI compiled into the package. The running library
answers, so the first call in a session also starts PARI.

## Usage

``` r
pari_version()
```

## Value

A [package_version](https://rdrr.io/r/base/numeric_version.html) of
length one.

## Examples

``` r
pari_version()
#> [1] ‘2.19.1’
```
