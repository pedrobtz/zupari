# Divisors and multiples

The greatest common divisor, the least common multiple, and the divisors
of a number.

## Usage

``` r
pari_gcd(x, y = NULL)

pari_lcm(x, y = NULL)

pari_divisors(x, flag = 0)

pari_numdiv(x)

pari_sigma(x, k = 1)
```

## Arguments

- x, y:

  Numbers, handles or text. Without `y`, `x` is a vector, and the result
  is for all of its entries.

- flag:

  With 1, `pari_divisors()` gives each divisor together with its
  factorisation.

- k:

  The power: `pari_sigma()` adds the `k`-th powers of the divisors.

## Value

A handle of class `zupari_gen`. `pari_divisors()` gives a row vector in
increasing order.

## Details

The arguments are integers, and can be anything that GP's functions
take: `pari_gcd()` and `pari_lcm()` work on fractions and polynomials
too.

`pari_divisors()` factors `x` first. `pari_numdiv()` and `pari_sigma()`
also do, and the time that takes grows fast with the size of the prime
factors.

## Arguments

Each argument is a handle, an R number or text, and text is read as a GP
expression. R computes an argument before PARI sees it, and rounds: in
R, `2^127 - 1` is `2^127`. So a number beyond `2^53 - 1` is an error.
Give it as text: `pari_isprime("2^127 - 1")`.

The result is what
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
gives for the same function.

## See also

[`pari_factor()`](https://pedrobtz.github.io/zupari/reference/pari_factor.md),
and
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
for all other functions.

## Examples

``` r
pari_gcd(12, 18)
#> 6
pari_lcm(12, 18)
#> 36
pari_gcd("x^2 - 1", "x^3 - 1")
#> x - 1
pari_gcd(c(12, 18, 27))
#> 3

pari_divisors(28)
#> [1, 2, 4, 7, 14, 28]
pari_numdiv(28)
#> 6
pari_sigma(28)
#> 56
pari_sigma(28, k = 2)
#> 1050
```
