# PARI's memory and precision

Reads or changes the options of the running PARI. Handles that exist
stay valid.

## Usage

``` r
pari_options(stack = NULL, stack_max = NULL, precision = NULL)
```

## Arguments

- stack:

  Bytes of stack every call starts with. `"8M"` by default.

- stack_max:

  Bytes the stack may grow to. `"1G"` by default. At least `stack`.

- precision:

  Decimal digits of a real number, such as the value of `Pi`. 38 by
  default.

  The two sizes are whole numbers, or text with a unit: `"64M"`. As in
  GP, `k`, `M`, `G` and `T` are powers of 1000. An option that is `NULL`
  keeps its value.

## Value

A list of `stack`, `stack_max` and `precision`, in bytes and digits.
When an option is set, the list has the old values and is invisible.

## Details

PARI computes on a stack of its own, which grows when it is needed. A
computation that needs more than `stack_max` raises an error of class
`zupari_e_STACK_error`. Raising `stack_max` costs nothing until a
computation uses it: it takes address space, not memory.

PARI rounds `stack_max` up to whole pages of memory. If the system
cannot give that much, PARI warns and takes less, so read the option
back after asking for a lot.

## Examples

``` r
old <- pari_options(stack_max = "2G", precision = 60)
pari("Pi")
#> 3.14159265358979323846264338327950288419716939937510582097494

# Put the old values back
do.call(pari_options, old)
str(pari_options())
#> List of 3
#>  $ stack    : num 8e+06
#>  $ stack_max: num 1e+09
#>  $ precision: num 38
```
