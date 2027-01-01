# An elliptic curve

Prepares the elliptic curve with the given coefficients.

## Usage

``` r
pari_ellinit(x, domain = NULL)
```

## Arguments

- x:

  The coefficients: a vector of numbers, text such as
  `"[0, -1, 1, -10, -20]"`, or a handle.

- domain:

  Where the curve is defined. By default it follows from the
  coefficients. A prime `p` gives the curve modulo `p`.

## Value

A handle of class `zupari_gen`. It is an empty vector when the
coefficients define no elliptic curve, because the discriminant is 0.

## Details

The five coefficients `c(a1, a2, a3, a4, a6)` stand for the curve y^2 +
a1 x y + a3 y = x^3 + a2 x^2 + a4 x + a6. Two coefficients `c(a4, a6)`
are the short form, y^2 = x^3 + a4 x + a6.

Read the parts with
[`pari_get()`](https://pedrobtz.github.io/zupari/reference/pari_call.md):
`"disc"` is the discriminant and `"j"` the j-invariant. Other functions,
such as `pari_call("ellap", curve, 7)`, take the curve as an argument.

The name of a curve, such as `'"11a1"'`, needs PARI's database of
curves. zupari does not have it, so that is an error.

## Arguments

Each argument is a handle, an R number or text, and text is read as a GP
expression. R computes an argument before PARI sees it, and rounds: in
R, `2^127 - 1` is `2^127`. So a number beyond `2^53 - 1` is an error.
Give it as text: `pari_isprime("2^127 - 1")`.

The result is what
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
gives for the same function.

## See also

[`pari_bnfinit()`](https://pedrobtz.github.io/zupari/reference/pari_bnfinit.md)
for number fields.

## Examples

``` r
curve <- pari_ellinit(c(0, -1, 1, -10, -20))
pari_get(curve, "disc")
#> -161051
pari_get(curve, "j")
#> -122023936/161051
pari_call("ellap", curve, 7)
#> -2
pari_call("elltors", curve)
#> [5, [5], [[5, 5]]]
```
