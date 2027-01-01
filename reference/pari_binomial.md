# Binomial coefficients, Fibonacci and Bernoulli numbers

Exact values, of any size.

## Usage

``` r
pari_binomial(n, k = NULL)

pari_fibonacci(n)

pari_bernfrac(n)
```

## Arguments

- n:

  A whole number, a handle or text. `pari_binomial()` also takes a
  fraction or a polynomial, as text.

- k:

  The lower index. Without it, the result is the vector of all binomial
  coefficients of `n`.

## Value

A handle of class `zupari_gen`. `pari_bernfrac()` gives a fraction, with
-1/2 for `n = 1`.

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
pari_binomial(100, 50)
#> 100891344545564193334812497256
pari_binomial(5)
#> [1, 5, 10, 10, 5, 1]
pari_binomial("1/2", 3)
#> 1/16
pari_fibonacci(100)
#> 354224848179261915075
pari_bernfrac(12)
#> -691/2730
```
