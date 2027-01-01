# A number field

Prepares the number field that an irreducible polynomial defines, and
computes its class group and units.

## Usage

``` r
pari_bnfinit(x, flag = 0, tech = NULL)
```

## Arguments

- x:

  An irreducible polynomial with integer coefficients and leading
  coefficient 1: text such as `"x^2 + 23"`, or a handle.

- flag:

  With 1, all data is kept in algebraic form. That takes longer, and
  functions that use the field later cannot fail for want of precision.

- tech:

  Technical settings as a vector, which PARI's manual describes.

## Value

A handle of class `zupari_gen`.

## Details

Read the parts with
[`pari_get()`](https://pedrobtz.github.io/zupari/reference/pari_call.md):
`"clgp"` is the class group, `"no"` its order, `"disc"` the
discriminant, `"zk"` an integral basis, `"fu"` the fundamental units and
`"reg"` the regulator. Other functions, such as
`pari_call("bnfisprincipal", field, ideal)`, take the field as an
argument.

The class group and the units rely on the generalised Riemann
hypothesis, which is not proven. `pari_call("bnfcertify", field)` gives
1 when it has proven the result without it.

## Arguments

Each argument is a handle, an R number or text, and text is read as a GP
expression. R computes an argument before PARI sees it, and rounds: in
R, `2^127 - 1` is `2^127`. So a number beyond `2^53 - 1` is an error.
Give it as text: `pari_isprime("2^127 - 1")`.

The result is what
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
gives for the same function.

## See also

[`pari_ellinit()`](https://pedrobtz.github.io/zupari/reference/pari_ellinit.md)
for elliptic curves.

## Examples

``` r
field <- pari_bnfinit("x^2 + 23")
pari_get(field, "no")
#> 3
pari_get(field, "disc")
#> -23
pari_get(field, "zk")
#> [1, 1/2*x - 1/2]
```
