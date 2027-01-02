# Assurance

How this package meets the shared `assurance.md` rules. CI checks this
file (r-actions `assurance.yml`), so keep the headings and table
columns as they are.

- **Statuses:** a cell is a fact, `gap #<issue>` or `n/a: <reason>`.
- **Gaps:** the issue is the roadmap stage that fills it.

## Kinds

`compiled` `untrusted-input` `spec` `lifecycle`

## Required checks

`Where` names the workflow file under `.github/workflows/` that runs the
check. Add `(own)` when that workflow is the package's own rather than a
call to r-actions.

| Check         | Status | Where |
| ------------- | ------ | ----- |
| sanitizers    | done   | native-checks.yaml |
| valgrind      | done   | native-checks.yaml |
| rchk          | done   | native-checks.yaml |
| gctorture     | done   | gctorture.yaml |
| analyzers     | done   | native-checks.yaml |
| alloc-failure | done   | alloc-failure.yaml |
| mutation      | gap #8 |       |
| fuzz          | done   | fuzz.yaml |
| fuzz-reach    | gap #8 |       |

## Boundaries

One row per boundary the package crosses. An oracle knows the answer.
"No crash" is not an oracle.

<!-- markdownlint-disable MD013 -->
| Boundary                       | Oracle                                                            | Carried by |
| ------------------------------ | ----------------------------------------------------------------- | ---------- |
| PARI's algorithms, as imported | upstream's expected output, `src/test/32`, file by file           | `tools/replay/run.sh`, in `platforms.yaml` |
| GP source text, parsed         | parse, print and parse again gives an equal value                 | `tools/fuzz/harness.c`, in `fuzz.yaml` |
| PARI values, printed           | expected text from PARI's own test suite, through the same bridge | `tools/replay/run.sh`, in `platforms.yaml` |
| R values to PARI               | round trip to the original R value; C's own text of it; `gmp` for big integers | `test-convert.R`, `test-gmp.R`, `test-exact.R` |
| PARI values to R               | round trip to the original R value; GP expressions of powers of two | `test-convert.R`, `test-exact.R` |
| Operators on handles           | the same expression as GP text; `gmp` for big integers            | `test-ops.R`, `test-gmp.R` |
| GP functions called by name    | the same call written as GP text, one per argument signature      | `test-call.R` |
| Named functions                | the same call written as GP text, and a published value           | `test-functions.R` |
| Number fields and curves       | Cremona's tables of elliptic curves and OEIS, as single values     | `test-functions.R` |
| Number fields of degree above 2 | gap #19 | gap #19 |
| Vectors that only look like a PARI structure | gap #22 | gap #22 |
| Integer sequences              | OEIS b-files for a fixed list of A-numbers                        | `test-oeis.R`, in `coverage.yaml`: not in the tarball |
<!-- markdownlint-enable MD013 -->

## Objects

One row per object that outlives the call that made it. "Sequences" is
the test of its out-of-order use. The guard columns name the test, or say
why the guard cannot apply.

| Object                                  | Sequences | Fork   | Unwind | Owner  |
| --------------------------------------- | --------- | ------ | ------ | ------ |
| `zupari_gen` handle                     | `test-handles.R`: released in three orders, copied; `test-serialize.R`: saved and read in the same and in a new process; `test-unload.R`: used and freed after an unload and a reload | `test-fork.R`: used and freed in a child, which then unloads and quits | `test-interrupt.R`, `alloc-failure.yaml`: no value, no handle; `selftest.c`: freed while PARI runs | `selftest.c`, `test-unload.R`: a handle of an earlier start of PARI is refused; `test-handles.R`: one without a value too |
| PARI's own state: stack, signal handler | `test-stack.R`: use, overflow, resize, use again; `selftest.c`: stop and start | `test-fork.R`: a child computes what its parent does, and its end leaves the parent's state alone | `test-interrupt.R`: a known result after each interrupt; `selftest.c`: interrupted at 400 moments | `test-interrupt.R`, `selftest.c`: `SIGINT` is the host's after success, an error and an interrupt |

## Limits

One row per limit the package enforces. "Straddled by" is the test of
`limit - 1`, `limit` and `limit + 1` on every path that reaches it.

| Limit                         | Unit          | Straddled by |
| ----------------------------- | ------------- | ------------ |
| `stack_max`                   | bytes         | `test-stack.R`, `test-options.R` |
| C stack left for PARI         | bytes         | `test-stack.R`; `selftest.c`, "a small C stack" |
| `precision`                   | digits        | `test-options.R` |
| sizes, `2^53` bytes at most   | bytes         | `test-options.R` |
| arguments of a GP function    | count         | `test-call.R` |
| R integer range               | integer value | `test-exact.R` |
| whole doubles in, `2^53 - 1`; out, `2^53` | integer value | `test-exact.R` |
| largest double                | real value    | `test-exact.R` |
| smallest double, `2^-1074`    | real value    | `test-exact.R` |
| exponent of `pari_real()` text | digits       | `test-exact.R`, nine and ten |
