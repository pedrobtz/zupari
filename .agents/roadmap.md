# zupari: roadmap

Status: approved 2027-01-01. Implements [design.md](design.md).
Target: v0.1.0, the first CRAN release.
Tracking: [v0.1.0 (#1)](https://github.com/pedrobtz/zupari/issues/1),
with one sub-issue per stage.

## Stages

<!-- markdownlint-disable MD013 -->
| Stage | Title | CI | Issue | Pull request | Done |
| --- | --- | --- | --- | --- | --- |
| 0 | [Package identity](#stage-0--package-identity) | quick | [#2](https://github.com/pedrobtz/zupari/issues/2) | [#13](https://github.com/pedrobtz/zupari/pull/13) | 2027-01-01 |
| 1 | [Vendor PARI](#stage-1--vendor-pari) | full | [#3](https://github.com/pedrobtz/zupari/issues/3) | [#14](https://github.com/pedrobtz/zupari/pull/14) | 2027-01-01 |
| 2 | [Handles and errors](#stage-2--handles-and-errors) | quick | [#4](https://github.com/pedrobtz/zupari/issues/4) | [#16](https://github.com/pedrobtz/zupari/pull/16) | 2027-01-01 |
| 3 | [Conversion](#stage-3--conversion) | quick | [#5](https://github.com/pedrobtz/zupari/issues/5) | [#17](https://github.com/pedrobtz/zupari/pull/17) | 2027-01-01 |
| 4 | [Calling any function](#stage-4--calling-any-function) | quick | [#6](https://github.com/pedrobtz/zupari/issues/6) | [#18](https://github.com/pedrobtz/zupari/pull/18) | 2027-01-01 |
| 5 | [Interrupts, forks and saving](#stage-5--interrupts-forks-and-saving) | full | [#7](https://github.com/pedrobtz/zupari/issues/7) | [#20](https://github.com/pedrobtz/zupari/pull/20) | 2027-01-02 |
| 6 | [Assurance](#stage-6--assurance) | quick | [#8](https://github.com/pedrobtz/zupari/issues/8) | | |
| 7 | [Full CI](#stage-7--full-ci) | full | [#9](https://github.com/pedrobtz/zupari/issues/9) | | |
| 8 | [v0.1.0 readiness](#stage-8--v010-readiness) | quick | [#10](https://github.com/pedrobtz/zupari/issues/10) | | |
| 9 | [Review](#stage-9--review) | full | [#11](https://github.com/pedrobtz/zupari/issues/11) | | |
<!-- markdownlint-enable MD013 -->

## CI plan

One small check while a pull request is open, and the full set once, when it
is finished (maintainer, 2027-01-01).

1. **Test locally, then push.** The suite and `devtools::check()` pass on the
   developer's machine before the pull request is opened. CI confirms; it is
   not the place to find out.
2. **Every push runs one job:** R CMD check on Ubuntu R-release. The
   repository variable `R_ACTIONS_PR_CI` is `lean`, and a newer push cancels
   the older run.
3. **A `full` stage takes the `full-ci` label once,** after its last push, and
   merges with no push in between. Never add the label at creation: that
   starts every workflow twice.
4. **No other workflow starts on a push to a pull request.** `assurance`,
   `native-checks`, `vendor` and `platforms` listen only for `full-ci` being
   added (`types: [labeled]`), a weekly schedule and a dispatch. `gctorture`,
   `fuzz`, `alloc-failure` and `mutation` have no `pull_request` trigger.
5. **A merge starts no check.** The repository allows merge commits only. A
   branch is up to date with main before it merges, so the merge commit has
   the tree the pull request checked.

The full set is planned four times: Stage 1, Stage 5, Stage 7, and once on the
release commit in Stage 9. A failed full run is fixed with everything it
found in one push, then the label is removed and added again.

This departs from the shared CI rules in two ways. Stages 2 to 4 change C and
merge on the quick check, so each runs its tests under `gctorture(TRUE)` and
an address-sanitizer build locally; Stages 5 and 7 are the authority.
Any stage that patches PARI also runs the replay locally. Stages 7
and 8 skip the second full run on their merge commits, because Stage 9 runs
it on the commit that is released.

## Stage 0 — Package identity

**Issue.** [#2](https://github.com/pedrobtz/zupari/issues/2), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `quick`.

**Goal.** The package says what it is, under the right licence, with the CI
plan above in place.

**Work.**

- `DESCRIPTION`: real Title, Description and `Authors@R`, with the PARI group
  as `cph`; `License: GPL (>= 2)`; remove the MIT `LICENSE` files.
- README text in place of the scaffold's.
- `R_ACTIONS_PR_CI` set to `lean`. `pkgdown.yaml` replaced by the r-actions
  caller, which does not run on pull requests.
- `.agents/assurance.md` with the kinds `compiled`, `untrusted-input`, `spec`
  and `lifecycle`, and the `assurance.yml` caller with `ungated-jobs: fail`.
- The suite runs shuffled and prints its seed.

**Tests.**

- No behaviour is added. The scaffold's placeholder test is removed when
  Stage 1 brings a real one.

**Exit criteria.**

- A push to the pull request starts one R CMD check job and no other check
  beyond its gates, in under five minutes.
- `R CMD check` is clean on it, and `DESCRIPTION` has no placeholder.

**Design.** [§8](design.md#8-licence), [§11](design.md#11-decisions).

## Stage 1 — Vendor PARI

**Issue.** [#3](https://github.com/pedrobtz/zupari/issues/3), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `full — first compiled code and a vendored library on three platforms;
every later stage builds on it`.

**Goal.** PARI 2.19.1 compiles inside the package on Linux, macOS and Windows
with a C compiler and nothing else, and gives PARI's own answers.

**Work.**

- The import script in `tools/`: pinned tarball and checksum, the subset the
  design lists, generated files committed, every patch recorded.
- `configure` and `configure.win` for what differs by platform.
- An audit of PARI's source for what is unsafe inside R: memory, jumps,
  exits, signal handlers, shell, file and environment access, and output. Each
  finding is patched here or assigned to the stage that tests it.
- The patches, one file each in `tools/patches/`, as the design's patch rule
  says. No linked `stdout`, `stderr`, `printf`, `abort` or `exit`, checked
  with `nm -u`.
- The replay driver: a C program without R that sends each file of
  `src/test/in` through `gp_embedded()` and compares with `src/test/32`. The
  corpus is kept out of the tarball by `.Rbuildignore`.
- The `vendor`, `platforms` and `native-checks` callers. `platforms` runs the
  replay, one job per OS; `rchk` excludes the vendored objects.
- One R-visible call that returns PARI's version.

**Tests.**

- The import: re-running the script on the pinned tarball reproduces the
  committed tree, by `vendor.yml`.
- PARI's results: upstream's expected output, file by file, in the replay
  driver on all three platforms. Skipped files are listed with a reason
  (graphics, threads, `install()`, optional data packages).
- Each patch: a test that fails without it, in the driver or the R suite, and
  the replay unchanged with it.
- The version call: the version in the pinned manifest, in
  `tests/testthat/test-version.R`.

**Exit criteria.**

- The full set is green, the replay included.
- A build with no Perl on the `PATH` succeeds.
- The source tarball is under 5 MB, and the quick check under five minutes
  with `MAKEFLAGS=-j4`.
- Every audit finding has a patch, or a named later stage that tests it.
- The address and undefined-behaviour sanitizers are clean over the replay.

**Deviations.**

- 2027-01-01: no `configure.win`, and `configure` probes nothing about the
  platform. The preprocessor decides it in `paricfg.h` (design §6).
- 2027-01-01: no `vendor-upstream` caller. r-actions watches GitHub
  repositories only, and PARI is released from its own site.
- 2027-01-01: ten files of the corpus are compared with upstream's output after
  a recorded change, and nine are not run. `tools/replay/exceptions.tsv` gives
  each reason: an optional data package, or a feature that is compiled out or
  belongs to the `gp` program.

**Found here for later stages,** from the audit in `tools/patches/README.md`:

- Stage 2: reading and writing files, `~` in file names and plots exported to a
  file are open to GP text, and `secure` is not set yet. On Windows the whole of
  `stack_max` is allocated at once. PARI limits its recursion without knowing
  how much C stack R has used.
- Stage 5: `iferr()` and interrupts, and the Windows interrupt flag.

**Design.** [§6](design.md#6-vendoring-and-build),
[§9](design.md#9-testing-and-validation).

## Stage 2 — Handles and errors

**Issue.** [#4](https://github.com/pedrobtz/zupari/issues/4), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `quick`.

**Goal.** `pari()` evaluates an expression and returns a handle that prints,
and nothing PARI does wrong can take R down.

**Work.**

- PARI starts on first use. `pari()`, `print()` and `as.character()` on
  `zupari_gen`; finalizers.
- The catch block around every entry, `zupari_error` and its subclasses, and
  the stack reset on every exit.
- `pari_options()`: stack, stack limit and precision.
- PARI's output collected and sent to R after each call; shell, file and
  environment access blocked.
- The `alloc-failure`, `fuzz` and `gctorture` callers, with a harness for GP
  source text.

**Tests.**

- `pari()` and printing: expected values from PARI's corpus, in
  `test-pari.R`.
- Errors: the PARI error name for each class, and a correct result from the
  next call, in `test-errors.R`.
- `stack_max`: a computation that needs just under, exactly and just over the
  limit, in bytes, in `test-stack.R`.
- `install()`, `extern()`, `system()` and turning `secure` off: a marker file
  that must not appear, one case each, in `test-secure.R`.
- Reading files and environment variables (`readstr()`, `read()`, `getenv()`):
  a known file and variable whose contents must not come back, in
  `test-secure.R`. `secure` alone does not block these (probe, 2027-01-01).
- Output: captured by `capture.output()` and absent from the process's own
  `stdout`, in `test-output.R`.
- Handles: use after the stack is reset, and after `gc()` with other handles
  freed in any order, compared with text taken beforehand, in
  `test-handles.R`.
- GP source text: parse, print and parse again gives an equal value, in the
  fuzz harness.

**Exit criteria.**

- Every test above exists and was seen to fail.
- The suite passes locally under `gctorture(TRUE)` and the address sanitizer.
- Rows for the handle, the stack limit and GP text are in
  `.agents/assurance.md`.

**Deviations.**

- 2027-01-01: three more files of the corpus are compared after a recorded
  change, because `read()`, `write()` and `install()` are refused
  (`tools/replay/exceptions.tsv`).
- 2027-01-01: the round trip of the fuzz harness leaves out values whose text is
  not their source: real numbers, finite-field elements, closures, and
  polynomials with vectors as coefficients.
- 2027-01-01: Apple's clang has no libFuzzer, so the harness ran here with a
  driver of random mutations under the same sanitizers. Coverage-guided fuzzing
  starts with `fuzz.yaml`.
- 2027-01-01: `gctorture.yaml`, `fuzz.yaml` and `alloc-failure.yaml` have not run
  yet. GitHub dispatches a workflow only once it is on the default branch, so their
  first run comes after the merge.

**Found here for later stages.**

- Stage 5: a finalizer runs at exit and can run after `dyn.unload()`. Handles need
  to know which start of PARI they belong to, because `zp_stop()` frees them all.
- Stage 5: nothing interrupts a computation yet. Ctrl-C waits for its end.
- Stage 6: the fuzz job reports reach for `src/bridge.c` only; no floor is set.

**Design.** [§4](design.md#4-public-r-api-proposed),
[§5](design.md#5-embedding-pari-in-r).

## Stage 3 — Conversion

**Issue.** [#5](https://github.com/pedrobtz/zupari/issues/5), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `quick`.

**Goal.** Values cross between R and PARI exactly, or raise a classed error.

**Work.**

- R to PARI: integers, whole doubles, vectors and matrices; `pari_real()` for
  fractions.
- PARI to R: `as.integer()`, `as.double()`, `as.list()`, and `zuint` types
  when installed.
- Arithmetic operators on handles.

**Tests.**

- Round trips for every type in scope: the original R value, in
  `test-convert.R`.
- Limits: the integer range, `2^53` and the double range, each at one below,
  the limit and one above, in `test-exact.R`.
- Refusals: `NA`, `NaN`, infinities and fractions raise their class, in
  `test-exact.R`.
- Big integers: `gmp` in CI only, in `test-gmp.R`.
- Operators: the same expression given as GP text, in `test-ops.R`.

**Exit criteria.**

- Every test above exists and was seen to fail.
- No conversion path returns a rounded value without an error.

**Deviations.**

- 2027-01-01: no conversion to `zuint` types. `zuint` is on r-universe and not on
  CRAN, so it would need an extra repository. It waits until after 0.1.0 (design
  §3).

- 2027-01-01: the quick check still takes about five minutes, because it compiles
  PARI twice, for the vignette and for the check. A compiler cache inside the job
  was tried twice and left out. It worked on a Mac, 76 seconds down to 9, and for a
  small file on the runner, but there the second compile of PARI found nothing in
  the cache. The cause is not known.

**Found here for later stages.**

- Stage 4: `check_value()` in `R/convert.R` and `describe()` in `src/gen.c` are the
  conversion for the arguments of `pari_call()`. They refuse `TRUE` and `FALSE`.
- Stage 6: GP reads at most 19 digits of an exponent, leading zeros included, so
  the text `1e` with twenty zeros and a 1 is 1 and not 10. `pari_real()` refuses
  such text.

**Design.** [§4](design.md#4-public-r-api-proposed),
[§3](design.md#3-position-in-the-zu-family).

## Stage 4 — Calling any function

**Issue.** [#6](https://github.com/pedrobtz/zupari/issues/6), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `quick`.

**Goal.** Every GP function can be called by name from R, and the common ones
have an R function of their own.

**Work.**

- `pari_call()`, driven by the generated function table.
- The named `pari_*()` functions the design lists, each with a help page.
- Text arguments read as GP expressions.
- `pari_get()` for member functions.
- `as.pari()`, which converts an R value (maintainer, 2027-01-01).
- The Get started article and README led by the named functions, evaluated,
  with their output checked.

**Tests.**

- `pari_call()`: the same call written as GP text, for one function of each
  argument signature in the table, in `test-call.R`.
- Each `pari_*()` function: the same call written as GP text, and a published
  value, in `test-functions.R`.
- Text arguments: the same call with the expression passed as a handle, and
  quoted text reaching a function that needs it, in `test-call.R`.
- Refusals: an unknown name, a wrong number of arguments and a blocked
  function raise their class, in `test-call.R`.
- Number fields and curves: single values from Cremona's tables and OEIS, in
  `test-functions.R`.
- Sequences: OEIS b-files for a fixed list of A-numbers, in `test-oeis.R`.

**Exit criteria.**

- Every signature in the table is either called by a test or listed as
  unsupported, with a reason.
- The Get started article builds with `eval = TRUE`.

**Deviations.**

- 2027-01-01: the values of OEIS are not in the tarball, for their licence (design
  §9), so R CMD check skips `test-oeis.R`. It runs from a checkout: in `coverage.yaml`
  and in `devtools::test()`.
- 2027-01-01: LMFDB is not used, although the plan named it. Its licence could not be
  confirmed: the page that states it asks for a browser, and nothing was done to get
  past that. Three curves of Cremona's tables, and three class numbers and a regulator
  of OEIS, take its place. No published value checks a field of degree above 2.
- 2027-01-01: this stage patches PARI. Calling functions by name under the address
  sanitizer found `plotcopy()` reading past the end of an object (0019), and GP's
  `call()` reaching helpers that do not check their arguments (0020).
- 2027-01-01: 46 of the 252 signatures are unsupported, each with its reason in
  `tests/testthat/data/signatures-unsupported.tsv`.

**Found here for later stages.**

- Stage 5: `pari_call()` is one more entry that a user can interrupt. It goes through
  `zp_run()` like the others.

**Design.** [§4](design.md#4-public-r-api-proposed),
[§9](design.md#9-testing-and-validation).

## Stage 5 — Interrupts, forks and saving

**Issue.** [#7](https://github.com/pedrobtz/zupari/issues/7), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `full — signal handling with a separate Windows path, and changes to
finalizers`.

**Goal.** A handle and a running computation survive what an R session does to
them.

**Work.**

- Interrupts on Unix and on Windows, as the design decides, with the patches
  for loops that never check for one.
- A classed error for a handle loaded by `readRDS()` or from a workspace.
- Handles after `fork()`, and after the package is unloaded.

**Tests.**

- Interrupt: a child R process running a long `factor()` is interrupted. The
  time to the R condition is under a second, and the next call gives a known
  factorisation, in `test-interrupt.R` on all three platforms, five times in
  one process.
- Interrupt inside GP's `iferr()`: it still reaches R, in `test-interrupt.R`.
- Loops that do not poll by themselves, such as an empty `for()` and a huge
  division: the same one-second limit, in `test-interrupt.R`.
- R's own handler is back after success, an error and an interrupt, in
  `test-interrupt.R`.
- Saving: a handle loaded in a new process raises its class for every
  operation, and the process survives, in `test-serialize.R`.
- Fork: a child's converted result equals the parent's, in `test-fork.R`.
- Unload: each operation on a live handle raises its class, in
  `test-unload.R`.

**Exit criteria.**

- The full set is green, with the interrupt test run and not skipped on
  Windows.
- The handle's row in `.agents/assurance.md` has its sequence, fork, unwind
  and owner cells filled.

**Deviations.**

- 2027-01-02: the one-second limit is on the median of three to five interrupts in a
  process, and a single one may take ten. A busy runner holds up one of them; a loop
  that does not look for an interrupt holds up all.
- 2027-01-02: after an unload the exported functions are gone with the namespace, so
  only the methods raise `zupari_unloaded_error`. A copy of a function that someone
  kept fails with an error of R's own.
- 2027-01-02: 0012 was amended. GCC warned about writing to a file that is always
  `NULL`, which failed the Ubuntu job of `platforms.yaml` after Stage 4.
- 2027-01-02: an interrupt used to lose the memory that PARI was copying into, hundreds
  of megabytes after a few dozen. Patches 0023 and 0025 deal with it, but for the clones
  that `bnfinit()` and a few others make for themselves
  ([#21](https://github.com/pedrobtz/zupari/issues/21)).
- 2027-01-02: the first fuzzing of calls by name found that PARI reads inside a vector
  that only looks like one of its structures, which ends the process. Patch 0027 mends
  `znstar()`'s structure and the certificates of primality. The others, such as a `bnf`,
  are [#22](https://github.com/pedrobtz/zupari/issues/22).
- 2027-01-02: an interrupt could come between two statements that belong together, and
  PARI then freed a user's value twice, or left a list or a map with holes. Patch 0029
  makes interrupts wait there. One in a few dozen did harm in a loop over `local()`.
- 2027-01-02: valgrind had not run since Stage 1 and no longer finished in 45 minutes.
  The bridge mapped the whole of `stack_max` again after each entry. It now does so only
  when the stack has grown. The job may take 60 minutes.
- 2027-01-02: a run of libFuzzer on Linux with the mended harness found that `printf()`
  lost its text when the format was wrong. Patch 0030 mends it.
- 2027-01-02: `fuzz.yaml` found that `pari_close()` keeps pointers to the caches for
  modular forms that it frees, so a second stop in one process frees them again.
  Nor does a new start reset the number of digits, or the help that `addhelp()` changed.
  PARI has these without our patches. Patch 0031 mends them.
- 2027-01-02: fuzzing under LeakSanitizer found that `bnrL1()` loses its tables after an
  error or an interrupt. `subgrouplist()` and the plots did the same. Patch 0032 puts
  them in the list of 0025.

**Design.** [§5](design.md#5-embedding-pari-in-r).

## Stage 6 — Assurance

**Issue.** [#8](https://github.com/pedrobtz/zupari/issues/8), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `quick`. The scheduled workflows are dispatched once on main before it
starts.

**Goal.** Every check the package's kinds require is wired, and its results
have been read.

**Work.**

- The `mutation` caller, and a `reach-floor` for `fuzz`.
- Every row of `.agents/assurance.md` filled.
- Mutation survivors, fuzz reach and native coverage gaps read; missing
  oracles filed as issues. Only the package's own C counts, not PARI's.

**Tests.**

- One for each missing oracle found, in the file of the behaviour it belongs
  to.

**Exit criteria.**

- `assurance.yml` is green, and every remaining gap is closed or listed under
  "After 0.1.0" with a reason.

**Design.** [§9](design.md#9-testing-and-validation).

## Stage 7 — Full CI

**Issue.** [#9](https://github.com/pedrobtz/zupari/issues/9), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `full — every check, before the release candidate`.

**Goal.** Everything the quick check could not see is found and fixed.

**Work.**

- Before the pull request: dispatch the full set and step-100 `gctorture` on
  main once, and collect every finding.
- One pull request fixes them together.

**Tests.**

- One for each defect found, seen to fail before its fix.

**Exit criteria.**

- On the pull request's last commit, one `full-ci` run and one dispatched
  step-100 `gctorture` run are green.

**Design.** [§12](design.md#12-acceptance-criteria-for-010).

## Stage 8 — v0.1.0 readiness

**Issue.** [#10](https://github.com/pedrobtz/zupari/issues/10), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `quick`. It changes no code; Stage 9 runs the full set on the release
commit.

**Goal.** The package could be submitted as it stands.

**Work.**

- `Version: 0.1.0`, its `NEWS.md` heading, and `cran-comments.md` listing the
  r-actions legs as test environments.
- `urlchecker::url_check()` and `spelling::spell_check_package()` clean.

**Tests.**

- No behaviour is added.

**Exit criteria.**

- `devtools::check()` shows no error, warning or note beyond "New submission"
  and, if CRAN's check raises it, the installed size.
- Every acceptance criterion in the design is met or has a dated deviation.

**Design.** [§12](design.md#12-acceptance-criteria-for-010).

## Stage 9 — Review

**Issue.** [#11](https://github.com/pedrobtz/zupari/issues/11), sub-issue of
[v0.1.0](https://github.com/pedrobtz/zupari/issues/1).

**CI.** `full — one dispatched run on main, whose head is the release commit`.

**Goal.** The release candidate has been reviewed twice and its findings
fixed.

**Work.**

- `pkg-critical-review`, with its blocking and required findings fixed
  together in one pull request, on the quick check.
- `pkg-cran-review` on the fixed code.
- Then the full set and step-100 `gctorture`, dispatched once on main.

**Tests.**

- One for each finding that is a defect.

**Exit criteria.**

- Every blocking and required review issue is closed, and the
  `pkg-cran-review` table has no FAIL or WARN.
- The dispatched full run is green on main's head.

**Design.** [§12](design.md#12-acceptance-criteria-for-010).

## After 0.1.0

- [§3](design.md#3-position-in-the-zu-family): conversion to `zuint` types, which
  waits for `zuint` to be on CRAN.
- [§2](design.md#2-scope): R-shaped results and more named functions, which
  wait for evidence of which functions are used.
- [§13](design.md#13-open-questions), Q6: the optional data packages, which
  are large.
- [§5](design.md#5-embedding-pari-in-r): a saved format for handles, which
  needs its own encoder and decoder.

## Blocking open questions

None.
