# RFC 0100: `zupari`, number theory in R through a vendored PARI

Adopted from [RFC 0100](https://github.com/pedrobtz/packages/blob/6a9a44224e14f79c819bb449111918d41663eb29/rfcs/not-started/0100-zupari-number-theory-through-pari.md)
on 2027-01-01. This file is the single source of truth for the design; the RFC
is now a pointer here.

- **Status:** Accepted 2027-01-01. D1 and D2 are decided (§11): the package
  vendors PARI's C code and is unrelated to `rpari`. §1.2 keeps the case
  against building it, as background.
- **Date:** 2026-12-31.
- **Packages:** `zupari` (not yet created). No `Imports` outside base R.
  Vendors PARI 2.19.1 (GPL-2.0-or-later), so the package is
  GPL-2.0-or-later, not MIT (§8).
- **Number:** 0100. 0098 is on an open pull request (#319) and 0099 was
  taken by `dazwatch` in a session of 2026-12-31 whose branch is not on the
  remote yet. Renumber if that is wrong.
- **Source:** a conversation of 2026-12-31 that started from FLINT and found
  it covered in R; PARI's download page and installation guide; the CRAN
  page of `flint`; the PyPI pages of `cypari2` and the passagemath
  packages. §14 says what was read and what was not.
- **Checked by running it:** PARI 2.19.1 was built on one Intel Mac and
  called from R through a throwaway bridge, later on 2026-12-31 (§14).
  That corrected the interrupt, serialisation and `extern()` rules in §5
  and answered the size and speed questions of Stage 0 for that machine.
  Linux, Windows and arm64 are untested.

## 1. What zupari is

`zupari` gives R the PARI library: integer factorisation and primality
proving, polynomials over exact rings, number fields, elliptic curves,
L-functions and modular forms. PARI is compiled into the package, so
`install.packages()` is the whole installation on Linux, macOS and Windows.

> **Exact in, exact out, or a classed error. Never a rounded double.**

### 1.1 What zupari is not

- Not a computer algebra system for R. No symbolic calculus, no
  simplifier. `symengine` and `Ryacas` do that.
- Not ball arithmetic. Rigorous real and complex enclosures are FLINT's
  strength and the CRAN package `flint` has them.
- Not a GP shell. It evaluates GP expressions, but has no REPL, no
  readline, no plotting and no `install()` of foreign code.
- Not a big-integer vector type for the family. That is the `zubig` sketch
  ([base-layer candidates](https://github.com/pedrobtz/packages/blob/main/rfcs/candidates/base-layer-candidates.md) §4.1),
  which is MIT and small. See Q3.

### 1.2 The case against building it

- **An R interface already exists.** `rpari` (GitHub `MathOpenTools/RPari`,
  GPL-2.0-or-later, created 12 December 2026 and active, not on CRAN) drives
  a `gp` process in a persistent session, wraps the common functions as
  `pari_*`, and returns `gmp` numbers. Its README says a backend that links
  libpari is planned as an option. Helping there may be worth more than a
  second package.
- **The audience is small.** Number theorists use Sage, Magma or `gp`
  itself. R users who need a class group are rare, and no package in this
  portfolio needs one.
- **It breaks two family habits.** The licence is GPL, and the vendored
  code is the largest in the family by a wide margin (§8).
- **Vendoring is a permanent cost.** PARI releases about once a year, its
  build generates headers, and each release must be re-imported and
  re-checked on every CRAN platform.
- **The native kernel is the slow one.** Without GMP, PARI's own
  multiprecision kernel is used. On number theory the gap is small, 14 to
  23% in §7, but multiplying two 100,000-digit integers took 4.6 times as
  long.

### 1.3 The case for it

- **Installation is the product.** `rpari` needs `gp` on the `PATH`.
  `flint` needs the FLINT, MPFR and GMP system libraries. A package that
  installs from CRAN with nothing else is what neither offers, and it is
  what this family does.
- **In-process is a different thing from a pipe.** Values stay as PARI
  objects behind handles, with no printing and parsing between calls, and
  no child process to supervise.
- **PARI is the right library to vendor.** It is C, needs no other
  library, has no C++ runtime, and its GMP dependency is optional. FLINT,
  Singular and NTL all fail at least one of those.
- **The gap is real in R and closed in Python.** `cypari2` ships wheels
  for PARI, and passagemath publishes pip packages for PARI, Singular, NTL
  and LinBox. R has `rpari` over a pipe and nothing compiled in.

### 1.4 Existing packages

| Package | Engine | How it connects | System needs |
| --- | --- | --- | --- |
| `rpari` (GitHub) | PARI/GP | `gp` subprocess | `gp` installed |
| `flint` (CRAN, 0.1.5) | FLINT 3 | linked | flint, mpfr, gmp |
| `gmp` (CRAN) | GMP | linked | gmp |
| `Rmpfr` (CRAN) | MPFR | linked | mpfr, gmp |
| `symengine` (CRAN) | SymEngine | linked | none stated here |
| `m2r` (CRAN) | Macaulay2 | socket | Macaulay2 installed |

`flint`'s author says its classical number-theory side is small and grows
by request. No R package was found for Singular, NTL or LinBox.

## 2. Scope

**0.1.0:** start-up and shutdown of PARI inside R; handles; parsing GP
expressions; calling any GP function by name; about 20 named `pari_*()`
functions (§4); conversion both ways for
integers, rationals, reals, `Mod` values, polynomials, vectors and
matrices; errors and interrupts.

**0.2.0:** R-shaped results, such as a data frame of factors, and more named
functions: `nffactor`, `nfinit`, `ellap`, `ellrank`. An R-shaped result gets
its own name or argument, so that no 0.1.0 function changes what it returns.

**Out, with reasons:** `parfor` and PARI's threads (R is single-threaded
and the thread-safe build is a different ABI); plotting; `install()` and
`extern()` (they run arbitrary code; §5 says how they are blocked); the
optional data packages `elldata`, `galdata` and `seadata` (large; a
download helper may come later).

## 3. Position in the `zu*` family

- **No dependencies,** which the family rule requires and PARI allows.
- **`zuint`:** integers that fit 64 or 128 bits convert to `zuint` types
  when it is installed (`Suggests`), and to `character` otherwise. Decided
  2027-01-01: not in 0.1.0. `zuint` is on r-universe and not on CRAN, so a
  `Suggests` would need an extra repository. It waits until `zuint` is on CRAN.
- **`zubig`:** if it is ever built, `zupari` converts to and from it. It
  does not replace it: `zubig` is a vector type other packages link to,
  `zupari` is a library of algorithms behind handles.
- **`zucrypt`:** PARI can produce test vectors for modular arithmetic and
  curves, in tests only.
- **Python:** no counterpart. `cypari2` covers it.

## 4. Public R API (proposed)

```r
pari_gcd(12, 18)                     # common functions have their own name
pari_fibonacci(50)
pari_polroots("x^3 - 2")             # text is read as a GP expression

x  <- pari("2^127 - 1")              # parse a GP expression, get a handle
pari_call("isprime", x)              # any GP function, by name
as.pari(2)^128 + 1                   # convert an R value, then calculate
f  <- pari_call("factor", pari("2^128 + 1"))
as.character(x); as.double(x)        # explicit conversions only
as.list(f)                           # PARI matrix -> list of columns

K  <- pari_call("bnfinit", pari("x^3 - 2"))
pari_get(K, "clgp")                  # GP member functions

E  <- pari_call("ellinit", c(0, -1, 1, -10, -20))
pari_call("ellap", E, 7L)

pari_options(stack = "64M", stack_max = "4G", precision = 38)
```

- **Named functions.** Common GP functions are exported as `pari_*()`, each
  with a help page and named arguments. They are the main style in the
  documentation. In 0.1.0: `pari_gcd`, `pari_lcm`, `pari_factor`,
  `pari_divisors`, `pari_isprime`, `pari_nextprime`, `pari_precprime`,
  `pari_primes`, `pari_primepi`, `pari_eulerphi`, `pari_moebius`,
  `pari_numdiv`, `pari_sigma`, `pari_znorder`, `pari_binomial`,
  `pari_fibonacci`, `pari_bernfrac`, `pari_zeta`, `pari_polroots`,
  `pari_bnfinit` and `pari_ellinit`. Each returns what `pari_call()` returns
  for the same function.
- **Every other function** is reached through `pari_call("name", ...)`. There
  is no `pari$name()` form (maintainer, 2027-01-01), and no wrapper for all of
  PARI's roughly 1,100 functions, because each export needs a help page.
- **Text arguments** of both are read as GP expressions. A GP function that
  needs text takes it quoted for GP: `'"abc"'`.
- A handle is an external pointer of class `zupari_gen`. Arithmetic
  operators on handles call PARI.
- R integers and whole doubles below `2^53` convert on the way in. A double with a
  fraction is refused unless wrapped in `pari_real()`, because the caller
  must choose a precision.
- `as.integer()` and `as.double()` raise `zupari_inexact_error` when the
  value does not fit exactly. There is no silent rounding.
- Printing a handle prints PARI's own output, truncated to the console
  width.

Decided 2027-01-01, in Stage 2:

- **`pari()` takes one string.** `NA`, other lengths and other types raise
  `zupari_argument_error`. The text is a small program: newlines separate
  expressions, definitions stay, and the last value is returned. A program
  without a value, such as `print(1)`, returns `NULL` invisibly.
- **Text is GP source.** `print()` and `as.character()` keep the quotes of a GP
  string, so the text of an exact value can be evaluated again.
- **Error classes.** `zupari_<PARI's name>_error`, in PARI's own spelling:
  `zupari_e_INV_error`, `zupari_e_STACK_error`. A user finds the name in PARI's
  documentation and in `errname()`. Errors of zupari itself have lower-case
  names: `zupari_argument_error`, `zupari_handle_error`, `zupari_resized_error`
  and `zupari_busy_error`. All inherit from `zupari_error`, and carry the user's
  own call.
- **Sizes are decimal,** as in GP: `"64M"` is 64,000,000 bytes. A stack is
  8 MB at first and grows to 1 GB at most; precision is 38 digits. PARI rounds
  `stack_max` up to whole pages.
- **GP's backslash commands stay.** `\p 50` works as in GP. Those that
  touch files are blocked like the functions, and `\q` does nothing.

Decided 2027-01-01, in Stage 3. One internal function, `check_value()` with
`describe()` in C, converts every R value that enters PARI:

- **What converts.** Integers, and whole doubles up to `2^53 - 1` in size, become
  integers. A vector of length one is a number, any other length a row vector, a matrix a
  matrix, and a list a vector of its converted entries. Handles pass through.
  Text is GP source, one value for each string, evaluated in order; text without
  a value is an error. Numbers go over as C numbers, never as text.
- **Large doubles are refused** (maintainer, 2027-01-01), with an error that says to
  give the number as text. R computes an argument first, so `2^127 - 1` arrives as
  `2^127`, and a test for primality would answer for the wrong number. The bound is
  `2^53 - 1` and not `2^53`, because `2^53 + 1` arrives as `2^53`. It holds for each
  entry of a vector or matrix and for operators. `pari_real()` takes any finite
  double, because there the user asks for its binary value. The way out has no such
  bound: `as.double(pari("2^100"))` is exact, though that double is refused on the
  way in.
- **What does not.** `NA`, `NaN`, infinities, fractions, logical and complex
  values, `NULL`, arrays of more than two dimensions, and every object with a
  class raise `zupari_argument_error`. A class can change what the numbers mean:
  `bit64` keeps integers in the bits of doubles. Logical values are left out
  because they would come back as numbers; they can be added later.
- **Minus zero is 0.** PARI's integers and reals have one zero, and R's `==` does
  not tell the two apart. It is the only double that does not come back with the
  bits it had.
- **`pari_real(x, precision)`** has no default precision. A double is taken at its
  exact binary value, and text at the decimal number it spells, so `0.1` and
  `"0.1"` are different numbers. PARI rounds the precision up to whole words, which
  always hold a double in full. Text is a plain decimal number with at most nine
  digits of exponent.
- **PARI to R.** `as.double()` and `as.integer()` convert integers, fractions and
  reals that the R type holds exactly, subnormal doubles included, and raise
  `zupari_inexact_error` for others. `-2^31` is one of them, because its bits are
  R's `NA`. A real counts in full: `pari("0.1")` is not a double. PARI's real zero
  is 0. Anything else, infinities too, raises `zupari_type_error`.
- **Shape.** Both work on the entries of vectors, lists and matrices, and a matrix
  stays one. This departs from base R, where `as.double()` drops the dimensions.
  PARI keeps no row count for a matrix without columns, so it becomes 0 by 0.
- **No argument to round.** A user who wants a rounded double rounds in PARI first,
  as in `floor(x * "2^54") / "2^54"`, where the loss is written down.
- **No non-standard evaluation.** `pari()` takes text, not unquoted R code
  (maintainer, 2027-01-01). R's parser changes or rejects GP: long literals lose
  digits, `x -> y` is reversed, and `5!`, `[1,2;3,4]` and `7 % 3` do not parse.
- **Operators mean what GP's mean.** `%%` and `%/%` follow PARI: the remainder is
  never negative, so they differ from R for a negative divisor, and a fraction
  modulo an integer is a residue class. `*` and `^` on matrices are the matrix
  product and power. `==` compares whole values and gives one R logical.
- **Functions.** `abs()`, `sign()`, `floor()`, `ceiling()` and `trunc()` work on
  handles. The others of R's `Math` group are refused: `round()` breaks ties
  differently in PARI, and the rest need a precision.

Decided 2027-01-01, in Stage 4:

- **`as.pari(x)`** (maintainer, 2027-01-01) converts an R value by the rule above and
  returns a handle as it is. `pari()` runs GP code. It is an ordinary function, since
  nothing needs methods for it yet.
- **`pari_call()` reads PARI's own table** in the running library: the name and the
  codes of the arguments. PARI makes the closure, as its `call()` does, and zupari
  checks the codes first. No GP text is put together, so a value cannot change the
  meaning of a call.
- **`NULL` leaves an argument out,** in the middle or at the end, because `NULL` has no
  PARI value. An argument that GP requires raises `zupari_argument_error`, and so does a
  wrong number of them.
- **No argument names.** PARI's table has none. Its help text has, but as prose: one
  name there can be another in the manual, and some functions have no such line. A
  name in `...` raises `zupari_argument_error`. The named functions have names of
  their own.
- **Code is not an argument.** A code that takes GP source to run (`E`, `I`, `J`, with
  the variable `V`) or a variable to change (`W`, `&`) raises
  `zupari_function_error` when it is required, and `zupari_argument_error` when it is
  optional and given. PARI compiles such code inside the function's own scope, which a
  value cannot give, so the error says to write the call for `pari()`. A function
  value is an argument: `pari_call("apply", "n -> n^2", 1:3)`. The signatures
  concerned are in `tests/testthat/data/signatures-unsupported.tsv`. So is that of
  `gcharlocal`, of which PARI cannot make a closure.
- **Functions of GP code** are called in the same way, on copies of the values behind
  handles, because `f(~x)` may change its argument.
- **Structures keep results.** PARI stores what it computes from a curve or a field
  inside that value, behind the handle too. So the text of such a handle can grow. That
  is a cache: the parts that were there do not change.
- **Only names.** An operator or a helper of PARI, such as `_+_`, is not a name.
  Operators have R's notation. `pari_get(x, name)` reads `x.name`. An unknown name of
  either kind raises `zupari_function_error`.
- **`TRUE` and `FALSE` stay refused,** also for a flag. GP's flags are numbers, often
  with more than two values.
- **Named functions** have the defaults of GP, `x` or `n` for the first argument, and
  words where GP has one letter: `domain`, `order`. They add nothing to `pari_call()`.

## 5. Embedding PARI in R

This is where the bugs will be. Each rule needs a test.

- **Initialisation.** PARI starts on first use, without its signal
  handlers and without its own top-level `longjmp` target. R owns signals.
- **Errors.** Every entry from R runs inside PARI's catch block. A PARI
  error becomes an R condition of class `zupari_error` with PARI's error
  name as a subclass, and the PARI stack pointer is restored before
  `Rf_error()` is called. Decided 2027-01-01: the C code never calls
  `Rf_error()` for it. It returns the error, and R code raises the condition.
- **The other direction.** No R API call that can `longjmp` is made while
  PARI frames are live. Arguments are converted before the call and
  results after it.
- **Memory.** Results are cloned off the PARI stack to the heap, the stack
  is reset on every exit, and the external pointer's finalizer unclones.
  This is `cypari2`'s model. The stack is a virtual one with a small
  initial size and a large reserve, so "the PARI stack overflows" becomes
  growth, then a classed error at `stack_max`. Decided 2027-01-01: the external
  pointer and its finalizer exist before the clone does, so a failed R
  allocation leaks nothing. On Windows the reserve is address space, and memory
  is committed as the stack grows (patch). GP code that resizes the stack itself
  is abandoned by PARI, which is an error here.
- **C stack.** Decided 2027-01-01: each entry tells PARI how much R has left, from
  `Cstack_info()`, because PARI measures only the whole. PARI did not check while
  it copied, printed or compared a value, so a deep enough one ended the process;
  a patch adds the check. Copying may use a sixteenth of the room, so that what
  could be made can also be printed and freed.
- **Interrupts.** PARI does not poll a callback on Unix. Its own `SIGINT`
  handler calls `cb_pari_sigint`, which raises a PARI error and jumps out
  of the computation from inside the handler; `BLOCK_SIGINT_START` defers
  that around critical sections. R's handler only sets a flag that PARI
  never reads, so with it a running computation ignored Ctrl-C until it
  finished. The rule for Unix is therefore: install PARI's handler on
  entry, restore R's on every exit, and turn the PARI error into an R
  interrupt. In the test that stopped a factorisation at once and the next
  call worked. Windows is different: `new_chunk()` checks the flag
  `win32ctrlc`. Decided 2027-01-01: during a call a timer sets that flag
  every 100 ms, and `cb_pari_sigint` runs `R_CheckUserInterrupt()` inside
  `R_ToplevelExec()`, then returns or raises the PARI error. This is the
  one R call made while PARI frames are live; `R_ToplevelExec()` contains
  its jump. Nested calls into PARI are refused and unclones are queued
  while it runs. It was chosen because only R's own check covers Rterm,
  Rgui and RStudio.
  Loops that never reach the check get it by patch (§6). GP's `iferr()`
  must not swallow an interrupt. On every platform a long
  `factor()` must stop within a second of Ctrl-C.
  Decided 2027-01-02: an interrupt is not a PARI error. The bridge jumps straight
  to its own catch block, which `iferr()` cannot do anything about. R's handler
  is then put back and R is given the interrupt, so it does what it does in R code:
  on Unix by raising the signal again, on Windows by signalling the condition that
  the check caught. Where R does not take it, because interrupts are suspended or a
  handler resumes, the call fails with `zupari_interrupt_error`. Where the process
  ignores `SIGINT`, so does PARI. The Windows way also compiles on Unix, for tests.
- **Shell access.** Leaving `install()`, `extern()` and `system()` out of
  the R API does not remove them: a GP string can call them, and
  `extern("echo reachable")` ran. `zupari` sets `default(secure, 1)` at
  start-up, which blocked it. GP code could not turn it off again, because
  PARI asks `cb_pari_ask_confirm`, which must stay unset. Each function
  needs a test. It does not cover everything: `readstr()` and
  `getenv()` still worked with it on (probe, 2027-01-01). Those, and any
  other file or environment access, are blocked too, by patch if needed.
  Decided 2027-01-01: everything that opens, lists or removes a file is compiled
  out, and so is the expansion of `~` and `$HOME`. Optional data packages, such
  as `galpol`, therefore count as not installed.
- **Output.** PARI's output and error streams are collected during a call
  and passed to `Rprintf()` and `REprintf()` after it, because printing from R
  can jump. Nothing writes to `stdout` directly. What was printed before an
  error is passed on too, before the error is raised.
- **Forks.** After `fork()` (for example `parallel::mclapply`) the child
  has a copy of the PARI stack. Handles are valid in the child and results
  cannot come back as handles; they must be converted first. Documented
  and tested, not prevented.
- **Serialisation.** Decided 2027-01-01: in 0.1.0 a handle does not survive
  `saveRDS()` or a saved workspace. Its pointer loads as `NULL`, and any use
  raises a classed error that says to convert the value before saving. A
  loaded workspace never crashes and never gives a different value. Neither
  ready-made format is safe (probes, 2027-01-01). Text written at each real's
  own precision came back identical for only about half of 20,000 reals. PARI's
  binary format stores variables by number, so it can swap them silently in
  another session, and it follows corrupt addresses. A later version can add
  `zupari`'s own checksummed format, computed when R serialises the handle.
- **Unloading.** `pari_close()` runs in `.onUnload`. Live handles become
  inert and raise a classed error on use. Decided 2027-01-02: each handle records
  the start of PARI it belongs to, and is refused after another. Its finalizer hangs
  on a weak reference, so that those still to come can be run before the library's
  code goes. R keeps the S3 methods of an unloaded package and empties its
  namespace, so `.onUnload` replaces them by one that raises
  `zupari_unloaded_error`; loading the package again brings them back.

## 6. Vendoring and build

- **What is imported:** `src/basemath`, `src/modules`, `src/language`,
  `src/kernel/none`, `src/headers`, `src/mt` (`mt.c` and `single.c`),
  `src/graph` (`plotport.c` and `plottty.c`, which the library compiles even
  with graphics off) and the system-specific files, from the release
  tarball. Not `doc/`, `examples/`, the test suite or the `gp`
  front end.
- **Generated files.** PARI's `Configure` writes `paricfg.h` and the
  kernel headers, and Perl scripts in `src/desc` build the function table
  from `src/functions`. All of that is run once at import time by a script
  in `tools/`, and the results are committed. The user's machine needs a
  C compiler and nothing else: no Perl, no `Configure`. An upstream build
  runs Perl three times, for `pari.desc`, `init.h` and `default.h`. Corrected
  2027-01-01: the release tarball ships `init.h`, `default.h` and the parser
  ready made, and the kernel files are concatenations, so the import needs no
  Perl either.
- **Configuration.** Decided 2027-01-01: the C preprocessor chooses what
  differs by platform (word size, endianness, `mmap`, the timer) in one
  committed `paricfg.h`, so nothing is probed on the user's machine. A small
  `configure` only adds `-fno-strict-aliasing`, as upstream's build does,
  because `R CMD check` warns when `Makevars` names such a flag. There is no
  `configure.win`.
- **Windows x64.** PARI redefines `long` as `long long` there, and upstream
  widens the constants `1L` and `1UL` with a script before it builds. The
  import does that once, and the one tree serves every platform.
- **Compiled out.** Decided 2027-01-01: `system()` and pipes, `install()`,
  GP's `getenv()` and `alarm()`, and all access to files. `default(secure, 1)` stays as a second
  barrier, and for what it covers beyond these.
- **Kernel.** Portable C at both levels (`none-none`). No assembly, so no
  per-architecture files and no trouble on arm64 or under UBSAN.
- **Patches.** PARI is patched wherever its code is not correct or safe
  inside R (D8): memory faults, jumps past R or past cleanup, `exit()` and
  `abort()`, signal handlers, shell, file and environment access, writing
  to `stdout`, loops that cannot be interrupted, undefined behaviour and
  compiler warnings. Each patch is a file in `tools/patches/`, listed with
  its reason in the vendored tree's `PROVENANCE`, has a test that fails
  without it, and is offered upstream. A patch never changes a mathematical
  result: PARI's own test suite is replayed after each one.
- **Size.** The release tarball is 5.3 MB with documentation and tests. The
  subset above, with its generated headers, is 9.7 MB unpacked and 2.6 MB
  as a `.tar.gz`: 177 C files and about 312,000 lines. CRAN's wall is 10 MB
  and under 5 MB is the aim (see `cran/cran-policy-summary.md`), so size is
  not an obstacle. The subset compiles by itself, without Perl (2027-01-01).
- **Compile time.** The static library took 40 seconds on six cores, about
  3.6 minutes of processor time. The linked `.so` is 10 MB, which
  `R CMD check` will note as a large installed size.

## 7. Performance targets

None are claimed. The question was whether the native kernel is fast
enough, with the limit set beforehand: if it is more than about three times
slower on all three tasks, D3 is reopened. It is not. Best of three runs
(two for `ellap`) on one Intel Mac, against PARI's x86-64 kernel with GMP:

| Task | Native | GMP | Ratio |
| --- | --- | --- | --- |
| Factor a 60-digit semiprime | 2.842 s | 2.432 s | 1.17 |
| `bnfinit`, one degree-6 field | 0.040 s | 0.035 s | 1.14 |
| `ellap` over the first 10^5 primes | 2.207 s | 1.799 s | 1.23 |
| 20 products of 10^5-digit integers | 0.092 s | 0.020 s | 4.6 |

The last row was added to show where GMP does matter. The `bnfinit` times
are too short to say more than "about the same". arm64 is not measured.

## 8. Licence

PARI is GPL version 2 or later. A package that compiles it in is a
derived work, so `zupari` is `GPL (>= 2)`. Consequences:

- It is the family's second copyleft member after the `zuxad` RFC (0017,
  AGPL), and the first one likely to be built.
- No MIT `zu*` package may `LinkingTo` or import it. It stays a leaf.
- GPL-2+ is ordinary on CRAN and ordinary for R users; R itself is
  GPL-2 | GPL-3. Unlike AGPL, banks do not usually prohibit it for
  internal use.

## 9. Testing and validation

- **Arithmetic and conversion:** round trips; `gmp` and `flint` where
  installed, in CI only.
- **Number theory results:** the outputs of PARI's own test suite
  (`src/test/32` or `64`), replayed through `pari()`.
- **Curves and fields:** single values from J. E. Cremona's tables of elliptic
  curves, and class numbers and a regulator from OEIS, in `test-functions.R`.
- **Sequences:** OEIS b-files for a fixed list of A-numbers.
- **Licence of these values,** decided 2027-01-01: OEIS is CC BY-SA 4.0, which a
  package under GPL version 2 or later cannot take in. Its values stay in the
  repository, in `tests/testthat/published/`, and out of the tarball. Their test is
  skipped where the file is absent, which includes R CMD check. Cremona's tables
  have the Artistic License 2.0. Single values, cited in `test-functions.R`, are
  checked everywhere.
- **No LMFDB,** decided 2027-01-01: its licence could not be confirmed, because its
  page asks for a browser, so none of its data is in the repository.
- **The embedding (§5):** scripted failures: an error in a nested call, an
  interrupt mid-factorisation, stack growth to the limit, fork, save and
  load, unload with live handles.
- **Memory:** gctorture and valgrind runs on the handle lifecycle.

Replaying PARI's test suite is the main defence against a bad import: it
is what upstream runs, so a wrong generated header shows up there.

Kinds for `.agents/assurance.md`: `compiled`, `untrusted-input` (GP source
text is input), `spec` and `lifecycle`. Corrected 2027-01-01 to the names the
shared standard knows.

## 10. Roadmap

The order of work, with its exit criteria, is in [roadmap.md](roadmap.md).

## 11. Decisions

D1, D2, D3, D7 and D8 are decided. The others are proposals the maintainer may
overturn.

- **D1. Build it, on vendored PARI C code.** Decided 2027-01-01 by the
  maintainer. `zupari` has no relation with `rpari`: it does not use it,
  contribute to it or wait for it.
- **D2. A GPL member in the family,** kept as a leaf (§8). Decided
  2027-01-01: it follows from D1, since PARI is GPL.
- **D3. Vendor PARI with its native kernel.** No GMP, no system library.
  Decided 2027-01-01 with D1. Linking a system `libpari` would give up the
  installation argument.
- **D4. Generic call, and names for the common functions.** 0.1.0 reaches
  everything through `pari_call()` and names about 20 functions `pari_*()`
  (§4). Decided 2027-01-01 by the maintainer. R-shaped results wait for
  0.2.0.
- **D5. No implicit rounding,** in either direction (§4).
- **D6. Single-threaded.** PARI's thread-safe build is not used.
- **D7. `pari_` prefix** for functions and `zupari_*_error` for
  conditions. Decided 2027-01-01 (Q4).
- **D8. Patch PARI when it is needed for correct behaviour inside R,** with
  no limit on the number of patches (§6). Decided 2027-01-01 by the
  maintainer.

## 12. Acceptance criteria for 0.1.0

- Installs from source on Linux, macOS and Windows with a C compiler and
  no other tool or library.
- Every rule in §5 has a test, and every oracle in §9 agrees.
- PARI's replayed test suite passes, with any skipped file listed and
  explained.
- An interrupted computation returns to the prompt within a second and
  the next call works.
- `R CMD check --as-cran` is clean on all r-actions legs, offline, under
  10 MB.

## 13. Open questions

- **Q1.** Settled 2027-01-01: build it on vendored PARI (D1).
- **Q2.** Who is the first user? No package here needs it. Without one,
  this stays below everything in the triage's "worth building next" list.
- **Q3.** Does `zupari` change the case for `zubig`? It gives big integers
  to end users, but not to MIT packages that need to link them.
- **Q4.** Settled 2027-01-01: keep the `pari_` prefix. The packages are
  unrelated, so `rpari`'s names do not matter.
- **Q5.** Settled: the name is free. On 2026-12-31 crandb returned
  `not_found` for `zupari`, and there was no `pedrobtz/zupari` repository.
- **Q6.** Should the optional data packages be a separate data package on
  r-universe, or a download helper?

## 14. Sources and verification

**Run on 2026-12-31**, after the first version of this file, on an Intel
Mac with R 4.6.2 and R's own C compiler. PARI 2.19.1 (tarball SHA-256
`419553b1…96fe2943`) was built as a static library twice, with
`--kernel=none` and with GMP, both without graphics, readline or threads. A
bridge of about 25 lines, not kept, called it from R:

- **Start-up** with `INIT_DFTm` only, so without PARI's signal handlers or
  its own jump target.
- **Errors:** 20,000 divisions by zero in a row became R errors, and the
  next call worked. A syntax error did too.
- **Stack:** growing past a 256 MB limit gave a PARI error, and the next
  call worked.
- **Interrupts, shell access and text round trips:** as §5 says.
- **Size and speed:** as §6 and §7 say.
- **Licence:** the tarball's `README` says GPL version 2 or any later
  version.

Handles, finalizers, output redirection, forks, `pari_close()`,
`R CMD check`, and compiler warnings under CRAN's flags were not tried.

**Read on 2026-12-31:**

- [PARI download page](https://pari.math.u-bordeaux.fr/download.html):
  2.19.1 of 15 November 2026, 5.3 MB tarball, GMP optional.
- [PARI installation guide](https://pari.math.u-bordeaux.fr/pub/pari/manuals/2.9.5/INSTALL.pdf)
  (2.9.5, old): kernel levels and `none`.
- [libpari guide](https://pari.math.u-bordeaux.fr/pub/pari/manuals/2.17.1/libpari.pdf)
  (2.17.1), first 100,000 characters only: initialisation, stack
  discipline, clones.
- [`flint` on CRAN](https://cran.r-project.org/web/packages/flint/index.html)
  and its
  [announcement](https://stat.ethz.ch/pipermail/r-help/2025-February/480598.html).
- [`cypari2`](https://pypi.org/project/cypari2/),
  [passagemath](https://github.com/passagemath) on PyPI.
- `rpari`: [its README](https://github.com/MathOpenTools/RPari) and
  `DESCRIPTION`. It imports `jsonlite`, `processx` and `utils`, and gives
  install steps for Linux, macOS and Windows. It was not run.
- [FLINT](https://flintlib.org/): bindings listed are Python, Julia,
  Haskell and C++.

**Not verified:**

- The rest of §5: clones and finalizers, output redirection, forks and
  unloading. It is written from knowledge of `cypari2` and earlier manuals,
  not from the 2.19.1 guide, whose later chapters were not read.
- Anything on Linux, Windows or arm64.
- That the function table can be generated at import time and committed.
  A 2005 thread on pari-dev says the build works without Perl; the 2.19.1
  build ran it (§6).
- The warning count of the imported tree.
- That no R binding exists for Singular, NTL or LinBox: searches found
  none, which is not proof.
- The RFC number (see the header).
