# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working
with code in this repository.

## Shared conventions

The portfolio’s shared rules (`workflow`, `r-package`, `ci`,
`native-code`, `correctness`, `assurance`) come from the
[r-skills](https://github.com/pedrobtz/r-skills) plugin’s `rules/`,
loaded at session start because of the marker above. Never copy them
here. Where this file and a shared rule disagree, this file wins for
this package. Cloud sessions do not load the plugin and run without
them.

## What this is

`zupari` gives R the PARI number theory library, compiled into the
package: integer factorisation, primality, polynomials, number fields,
elliptic curves and L-functions. Users evaluate GP expressions with
`pari()` and call any GP function by name with `pari_call()`. Values
stay in PARI behind handles. PARI’s C code is vendored, so the package
is GPL. There are no hard dependencies outside base R. It is not a
computer algebra system, not ball arithmetic, not a GP shell, and not a
big-integer vector type for other packages.

[`.agents/design.md`](https://pedrobtz.github.io/zupari/.agents/design.md)
is the specification, and it outranks this file. It records the RFC it
came from.

## Current state

Scaffolded 2027-01-01 with `create-pkg.sh`; no functionality yet, and
PARI is not vendored. The roadmap in
[`.agents/roadmap.md`](https://pedrobtz.github.io/zupari/.agents/roadmap.md)
takes it to v0.1.0.

## Versions and dependents

`v0.1.0` issue: [\#1](https://github.com/pedrobtz/zupari/issues/1).
Dependents: none, and by design no MIT `zu*` package may import or link
to this one (design §8).

## Commands

Only the shared commands so far. The PARI import script will live in
`tools/`.

## Architecture

To be written as stages land; see `.agents/design.md` §5 and §6. The
native layer is C, set up with `use_c()`: `src/zupari.c` is still the
empty stub.

## Invariants that are easy to break

Fixed by the design, not yet implemented. Design §5 has the full rules
for embedding PARI, and each one needs a test.

- **No R API call that can `longjmp` while PARI frames are live.**
  Convert arguments before the call and results after it. The one
  exception is the Windows interrupt check, inside `R_ToplevelExec()`.
  Otherwise R jumps over PARI’s catch block and leaves its state broken.
- **Restore the PARI stack pointer before `Rf_error()`**, and clone
  results to the heap before the stack is reset. Otherwise handles point
  at reused memory.
- **R’s `SIGINT` handler comes back on every exit**, errors included.
  PARI’s handler is installed only for the duration of a call.
- **`default(secure, 1)` is set at start-up and `cb_pari_ask_confirm`
  stays unset.** Otherwise a GP string can run shell commands.
- **Never round silently.** A conversion that is not exact raises
  `zupari_inexact_error`.
- **Installing needs a C compiler and nothing else.** No Perl and no
  PARI `Configure` on the user’s machine; generated files are committed.

## Testing

None yet: no conformance suite, helpers or runtime to report. The design
(§9) plans to replay PARI’s own test suite as the main check on the
import.

## Continuous integration

One small check per push, and the full set once, when a pull request is
finished. The “CI plan” in
[`.agents/roadmap.md`](https://pedrobtz.github.io/zupari/.agents/roadmap.md)
has the rules and the two places where they depart from the shared ones.
In short:

- Test locally before pushing. Push finished work, not work in progress.
- Add `full-ci` only for a stage marked `full`, once, after the last
  push, and never when creating the pull request.
- A workflow added here must not start on a push to a pull request.
  `R-CMD-check.yaml` is the only one that does.

Workflows now: `R-CMD-check.yaml`, `coverage.yaml` and
`cran-release.yaml` call r-actions. `pkgdown.yaml` is the scaffold’s
copy of the r-lib workflow, and still runs on pull requests until Stage
0 replaces it.

## Vendored native code

PARI 2.19.1, GPL-2.0-or-later, with the portable `none` kernel and
without GMP. Not vendored yet. To fill in when it is: the location under
`src/`, the import script and every local patch.

Patch PARI whenever its code is not correct or safe inside R: memory,
jumps, exits, signals, shell or file access. Never edit the vendored
files directly. Each patch is a file in `tools/patches/` with its reason
recorded and a test that fails without it. Replay PARI’s test suite
after each one, because a patch must not change a mathematical result.
