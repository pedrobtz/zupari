# Factor a number or a polynomial

The prime factors of an integer or a fraction, or the irreducible
factors of a polynomial.

## Usage

``` r
pari_factor(x, domain = NULL)
```

## Arguments

- x:

  A number or a polynomial: a number, a handle or text.

- domain:

  Where to factor, or a limit for the primes. By default the factors are
  complete, over the field that the coefficients of `x` belong to.

## Value

A handle of class `zupari_gen`: a matrix with the factors in the first
column and their exponents in the second.
[as.list()](https://pedrobtz.github.io/zupari/reference/as.double.zupari_gen.md)
splits it into the two columns. A negative number has the factor -1.

## Details

The factors of an integer are prime. PARI's tests for this are fast and
have no known exception.
[`pari_isprime()`](https://pedrobtz.github.io/zupari/reference/pari_isprime.md)
proves that a factor is a prime.

With a whole number `domain`, only primes below it are looked for, so
what is left over at the end may not be a prime. For a polynomial,
`domain` says which coefficients to factor over: `"Mod(1, 5)"` is the
field of five elements, and `"I"` the Gaussian rationals.

## Arguments

Each argument is a handle, an R number or text, and text is read as a GP
expression. R computes an argument before PARI sees it, and rounds: in
R, `2^127 - 1` is `2^127`. So a number beyond `2^53 - 1` is an error.
Give it as text: `pari_isprime("2^127 - 1")`.

The result is what
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
gives for the same function.

## See also

[`pari_isprime()`](https://pedrobtz.github.io/zupari/reference/pari_isprime.md),
[`pari_divisors()`](https://pedrobtz.github.io/zupari/reference/pari_gcd.md)

## Examples

``` r
pari_factor(360)
#> [2, 3; 3, 2; 5, 1]
pari_factor("2^128 + 1")
#> [59649589127497217, 1; 5704689200685129054721, 1]
pari_factor("x^4 - 1")
#> [x - 1, 1; x + 1, 1; x^2 + 1, 1]
pari_factor("x^4 - 1", "Mod(1, 5)")
#> [Mod(1, 5)*x + Mod(1, 5), 1; Mod(1, 5)*x + Mod(2, 5), 1; Mod(1, 5)*x + Mod(3,...

# The primes and their exponents
parts <- as.list(pari_factor(360))
as.integer(parts[[1]])
#> [1] 2 3 5
as.integer(parts[[2]])
#> [1] 3 2 1
```
