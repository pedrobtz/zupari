# Prime numbers

Test whether a number is prime, find the next prime or the one before,
and list or count primes.

## Usage

``` r
pari_isprime(x, flag = 0)

pari_nextprime(x, q = NULL)

pari_precprime(x)

pari_primes(n)

pari_primepi(x)
```

## Arguments

- x:

  A number, a handle or text. `pari_isprime()` also takes a vector, and
  answers for each entry.

- flag:

  How to prove that `x` is prime: 0 lets PARI choose, 1 is the
  Pocklington-Lehmer test, 2 is APRCL and 3 is ECPP.

- q:

  With a whole number `q`, the next prime that is 1 modulo `q`. With
  text such as `"Mod(3, 10)"`, the next one in that class.

- n:

  How many primes: the first `n`. With a vector `c(a, b)`, all primes
  from `a` to `b`.

## Value

A handle of class `zupari_gen`. `pari_isprime()` gives 1 for a prime and
0 for any other integer. `pari_precprime()` gives 0 when there is no
prime.

## Details

`pari_isprime()` gives a proof. `pari_nextprime()` and
`pari_precprime()` use a faster test with no known exception. Use
`pari_isprime()` on their result when you need certainty.

## Arguments

Each argument is a handle, an R number or text, and text is read as a GP
expression. R computes an argument before PARI sees it, and rounds: in
R, `2^127 - 1` is `2^127`. So a number beyond `2^53 - 1` is an error.
Give it as text: `pari_isprime("2^127 - 1")`.

The result is what
[`pari_call()`](https://pedrobtz.github.io/zupari/reference/pari_call.md)
gives for the same function.

## See also

[`pari_factor()`](https://pedrobtz.github.io/zupari/reference/pari_factor.md)

## Examples

``` r
pari_isprime("2^127 - 1")
#> 1
pari_isprime(c(2, 91, 97))
#> [1, 0, 1]

pari_nextprime(100)
#> 101
pari_nextprime(100, "Mod(3, 10)")
#> 103
pari_precprime("10^30")
#> 999999999999999999999999999989

pari_primes(10)
#> [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
pari_primes(c(100, 120))
#> [101, 103, 107, 109, 113]
pari_primepi(1000)
#> 168
```
