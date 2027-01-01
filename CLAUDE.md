# CLAUDE.md

<!-- markdownlint-disable-next-line MD013 -->
This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Shared conventions

<!-- r-skills: shared-rules -->

The portfolio's shared rules (`workflow`, `r-package`, `ci`, `native-code`,
`correctness`, `assurance`) come from the
[r-skills](https://github.com/pedrobtz/r-skills) plugin's `rules/`, loaded at
session start because of the marker above. Never copy them here. Where this
file and a shared rule disagree, this file wins for this package. Cloud
sessions do not load the plugin and run without them.

## What this is

`zupari` gives R the PARI number theory library, compiled into the package:
integer factorisation, primality, polynomials, number fields, elliptic curves
and L-functions. Users evaluate GP expressions with `pari()` and call any GP
function by name with `pari_call()`. Values stay in PARI behind handles.
PARI's C code is vendored, so the package is GPL. There are no hard
dependencies outside base R. It is not a computer algebra
system, not ball arithmetic, not a GP shell, and not a big-integer vector type
for other packages.

[`.agents/design.md`](.agents/design.md) is the specification, and it outranks
this file. It records the RFC it came from.

## Current state

PARI is vendored and compiles on all platforms. `pari()` evaluates GP text and
returns a handle, which prints, converts to R values and works with R's
operators. `pari_call()` calls any GP function by name, 21 common ones have a
function of their own, and `as.pari()` and `pari_real()` convert R values.
`pari_options()` sets the stack and the precision. Ctrl-C stops a computation. Handles
survive a fork, and raise an error after they are saved or the package is unloaded. The
roadmap in [`.agents/roadmap.md`](.agents/roadmap.md) takes
it to v0.1.0.

## Versions and dependents

`v0.1.0` issue: [#1](https://github.com/pedrobtz/zupari/issues/1). Dependents:
none, and by design no MIT `zu*` package may import or link to this one (design
§8).

## Commands

Besides the shared ones, all from the package root:

```sh
tools/vendor/import.sh                    # rebuild src/vendor and the corpus
tools/vendor/verify                       # the committed tree is the import's
make -C tools/replay -j4                  # the library and drivers, without R
(cd tools/replay/build && ./selftest)     # the bridge and the patches
tools/replay/run.sh                       # PARI's test suite, 3-4 minutes
tools/replay/run.sh galois lfun           # some files of it
tools/ci/check-symbols.sh tools/replay/build
bash tools/ci/platform.sh macos           # what CI runs on each system
FUZZ_CC=clang FUZZ_CFLAGS="-g -O1 -fsanitize=address,undefined" \
  FUZZ_OUT=<dir> tools/fuzz/build.sh      # the library for tools/fuzz/harness.c
```

For sanitizers, add `BUILD=build-san SAN="-fsanitize=address,undefined"` to
`make`, and `-d tools/replay/build-san/replay -t 1800` to `run.sh`. With Apple's
clang, also add `-fno-sanitize=function`. `import.sh` and `verify` download the
tarball; `import.sh -t <file>` and `verify <file>` use a copy. Do not import
while a replay runs: it rewrites the corpus.

Apple's clang has no libFuzzer. Compile `tools/fuzz/harness.c` with `-DSTANDALONE`
there, and give it files to replay, such as a finding of `fuzz.yaml`.

## Architecture

The native layer is C in three parts that do not mix:

- `src/vendor/pari/`: PARI. It has no R header.
- `src/bridge.c`: the one caller of PARI. It includes PARI's headers and no R
  header. `src/bridge.h` is its interface in plain C types, without `long`,
  which PARI redefines on Windows x64.
  `src/ticker.c` is its timer, and has neither.
- `src/init.c`, `src/gen.c`: the `.Call` routines. They include R's headers
  and `bridge.h`, and no PARI header. Each returns `list(value, error)`, and
  `native()` in `R/errors.R`, which makes every `.Call`, raises the error, so nothing
  in C jumps.

Every entry into PARI goes through `zp_run()`: it catches PARI's errors, gives
the PARI stack back on every exit and refuses a nested call. So R's jumps and
PARI's jumps never cross. What PARI prints is collected in the bridge and sent to
R after the call, also when it fails. The bridge links without R, and `tools/replay/`
tests it that way.

An R value enters PARI in one way only: `check_value()` in `R/convert.R` refuses what
is not exact, `describe()` in `gen.c` turns the rest into a `zp_arg` of plain C
numbers, and `arg_value()` in the bridge builds it on PARI's stack.

A call by name goes through `zp_call()`. It reads the argument codes of PARI's own table
(`entree`), checks the arguments against them, and lets PARI make and run the closure.
Each `pari_*()` function in `R/functions.R` is one line of `call_pari()`.

Interrupts work in one of two ways. On Unix PARI's `SIGINT` handler is in place for
the length of an entry and jumps to `zp_run()`. On Windows a ticker sets a flag, PARI
looks at it (`CHECK_CTRLC`, patch 0021), and the bridge asks R. Compile with
`-DPARI_POLL_INTERRUPTS` to get the second way on Unix; `platform.sh` runs the
selftest that way. A loop of PARI that neither allocates nor runs GP code needs its
own `CHECK_CTRLC`.

`src/Makevars.in` and `src/Makevars.win` list the vendored objects and are
written by the import script from the templates in `tools/vendor/`. `configure`
writes `src/Makevars`, only to add `-fno-strict-aliasing`. Everything that
differs by platform is decided by the preprocessor, in
`tools/vendor/paricfg.h`.

## Invariants that are easy to break

Fixed by the design, and only partly implemented. Design §5 has the full rules for
embedding PARI, and each one needs a test.

- **No R API call that can `longjmp` while PARI frames are live.** Convert
  arguments before the call and results after it. The one exception is the
  Windows interrupt check, inside `R_ToplevelExec()`. Otherwise R jumps over
  PARI's catch block and leaves its state broken.
- **Restore the PARI stack pointer before `Rf_error()`**, and clone results to
  the heap before the stack is reset. Otherwise handles point at reused memory.
- **R's `SIGINT` handler comes back on every exit**, errors included. PARI's
  handler is installed only for the duration of a call.
- **`malloc()` and jumps do not mix.** An interrupt can leave any statement of the
  bridge's that runs inside `zp_run()`. What allocates or changes a list there is
  inside `BLOCK_SIGINT_START` and `BLOCK_SIGINT_END`.
- **No finalizer outlives the library.** `R_unload_zupari()` runs those that are left.
  A handle knows its start of PARI, and is refused (`ZP_STALE`) after another.
- **A handle exists before its value.** `gen.c` makes the external pointer and its
  finalizer first, then asks PARI, so a failed R allocation leaks no clone.
- **PARI gets the room that is left on R's C stack,** from `Cstack_info()`, at
  each entry (`zp_c_stack()`). Without it, recursion deep inside R ends the
  process. Code that walks a value needs the check of patch 0013.
- **`default(secure, 1)` is set at start-up and `cb_pari_ask_confirm` stays
  unset.** It is the second barrier: shell, files and environment are compiled
  out by patches 0004 and 0012.
- **Never round silently.** A conversion to R that is not exact raises
  `zupari_inexact_error`, and a fraction on its way into PARI raises
  `zupari_argument_error` unless it goes through `pari_real()`. So
  does a double beyond `2^53 - 1`, which R may have rounded already. PARI's `rtodbl()`
  rounds, so do not use it.
- **A PARI `long` is 64 bits everywhere.** On Windows x64 `long` becomes
  `long long` by macro. Use PARI's own printf functions, or `%lld` with
  `(pari_llong)`, in a patch.
- **Installing needs a C compiler and nothing else.** No Perl and no PARI
  `Configure` on the user's machine; generated files are committed.

## Testing

Two suites. `tests/testthat/` runs in R. `tools/replay/` is C without R, and is
not in the tarball:

- `run.sh` sends each file of PARI's `src/test/in` to a process of its own and
  compares with `src/test/32`. `exceptions.tsv` lists the files that are not
  run, and those with a recorded deviation in `deviations/`, each with a reason.
  A mismatch is never a reason. The only normalisations are the line with the
  total time and carriage returns.
- `selftest.c` checks what `bridge.h` and the patches promise.

`test-call.R` calls one function of each argument signature that the library has. The
list is `tests/testthat/data/signatures.tsv`, and `signatures-unsupported.tsv` has the
others with a reason. A new release of PARI that brings a new signature fails the
test until it is in one of them. `tests/testthat/published/` has values of OEIS,
whose licence keeps them out of the tarball, so R CMD check skips `test-oeis.R`.

`tools/fuzz/harness.c` fuzzes GP text: an exact value must equal the value of its
own text. `tools/alloc-exercise.R` is what `alloc-failure.yaml` runs, once for each
allocation it makes fail.

`tests/testthat.R` runs the tests of each file in random order when
`CI` or `NOT_CRAN` is set, and prints its seed. `ZUPARI_TEST_SEED` repeats an
order. R CMD check and coverage both run that file.

## Continuous integration

One small check per push, and the full set once, when a pull request is
finished. The "CI plan" in [`.agents/roadmap.md`](.agents/roadmap.md) has the
rules and the two places where they depart from the shared ones. In short:

- Test locally before pushing. Push finished work, not work in progress.
- Add `full-ci` only for a stage marked `full`, once, after the last push, and
  never when creating the pull request.
- A workflow added here must not start on a push to a pull request.
  `R-CMD-check.yaml` is the only one that does.

`tools/ci/ubsan.supp` and `tools/ci/valgrind.supp` name the only two things the
sanitizer and valgrind jobs may ignore, each with its reason.

All workflows call r-actions. Those with a write token are pinned to a commit,
the others to `@v1`.

| Workflow | Starts on |
| --- | --- |
| `R-CMD-check.yaml` | every push to a pull request (one Ubuntu R-release check); full set on `full-ci`, Saturdays and dispatch |
| `native-checks.yaml` | `full-ci` being added, Saturdays and dispatch: sanitizers, valgrind, LTO, rchk, analyzers, CRAN's special builds |
| `platforms.yaml` | the same: `tools/ci/platform.sh` on Ubuntu, macOS and Windows; Ubuntu repeats the replay under sanitizers |
| `vendor.yaml` | the same: `tools/vendor/verify` |
| `assurance.yaml` | `full-ci` being added, Saturdays and dispatch |
| `gctorture.yaml`, `fuzz.yaml`, `alloc-failure.yaml` | Saturdays and dispatch |
| `coverage.yaml` | Saturdays and dispatch |
| `pkgdown.yaml` | a push to main, a release and dispatch |
| `cran-release.yaml` | a push to main that changes `CRAN-SUBMISSION`, and dispatch |

The package's weekly slot is Saturday from 07:00 UTC. Give a new workflow a
time in it, before 08:00. Build the site locally when a change reaches it,
because no pull request does.

## Vendored native code

PARI 2.19.1, GPL-2.0-or-later, with the portable `none` kernel and without GMP.
It is in `src/vendor/pari/`, written by `tools/vendor/import.sh` from the
tarball that `tools/vendor/manifest.tsv` pins. `PROVENANCE` there lists every
patch with its reason. `tools/patches/README.md` has the audit: what was found
unsafe inside R, and which patch or stage deals with it.

To take a new release: change the manifest and `inst/COPYRIGHTS`, run the
import, rebase the patches that no longer apply, look for new audit findings
and new upstream `Configure` tests, and replay. No workflow watches for
releases, because r-actions can only watch GitHub repositories.

Patch PARI whenever its code is not correct or safe inside R: memory, jumps,
exits, signals, shell or file access. Never edit the vendored files directly.
Each patch is a file in `tools/patches/` with its reason recorded and a test
that fails without it. Replay PARI's test suite after each one, because a patch
must not change a mathematical result.
