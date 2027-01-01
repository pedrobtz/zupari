# Riemann's zeta function

The value is a real or complex number with the precision that
[`pari_options()`](https://pedrobtz.github.io/zupari/reference/pari_options.md)
sets.

## Usage

``` r
pari_zeta(s)
```

## Arguments

- s:

  A number other than 1, a handle or text, such as `"1/2 + 14*I"` for a
  complex number.

## Value

A handle of class `zupari_gen`. For `s = 1`, where the function has a
pole, an error of class `zupari_e_DOMAIN_error`.

## Arguments

Each argument is a handle, an R number or text, and text is read as a GP
expression. R computes an argument before PARI sees it, and rounds: in
R, `2^127 - 1` is `2^127`. So a number beyond `2^53 - 1` is an error.
Give it as text: `pari_isprime("2^127 - 1")`.

The result is what
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
gives for the same function.

## Examples

``` r
pari_zeta(2)
#> 1.6449340668482264364724151666460251892
pari_zeta("1/2 + 14.134725*I")
#> 1.7674298356433245354517983702553313483 E-8 - 1.11020288948576643564804419097...
```
