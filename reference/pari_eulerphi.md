# Arithmetic modulo a number

Euler's function, the Moebius function, and the order of an element
modulo `n`.

## Usage

``` r
pari_eulerphi(x)

pari_moebius(x)

pari_znorder(x, order = NULL)
```

## Arguments

- x:

  A number, a handle or text. For `pari_znorder()`, a residue class such
  as `"Mod(2, 101)"`.

- order:

  A multiple of the order, if you know one. It saves a factorisation.

## Value

A handle of class `zupari_gen`, whose value is an integer.

## Details

`pari_eulerphi()` counts the numbers from 1 to `x` that have no factor
in common with `x`. `pari_moebius()` is 0 when a square divides `x`, and
otherwise 1 or -1, for an even or an odd number of primes. Both factor
`x`.

`pari_znorder()` gives the smallest power of `x` that is 1.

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
pari_eulerphi(36)
#> 12
pari_moebius(30)
#> -1
pari_moebius(12)
#> 0

# 2 generates all residues modulo 101
pari_znorder("Mod(2, 101)")
#> 100
```
