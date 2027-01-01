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
| gctorture     | gap #4 |       |
| analyzers     | done   | native-checks.yaml |
| alloc-failure | gap #4 |       |
| mutation      | gap #8 |       |
| fuzz          | gap #4 |       |
| fuzz-reach    | gap #8 |       |

## Boundaries

One row per boundary the package crosses. An oracle knows the answer.
"No crash" is not an oracle.

<!-- markdownlint-disable MD013 -->
| Boundary                       | Oracle                                                            | Carried by |
| ------------------------------ | ----------------------------------------------------------------- | ---------- |
| PARI's algorithms, as imported | upstream's expected output, `src/test/32`, file by file           | `tools/replay/run.sh`, in `platforms.yaml` |
| GP source text, parsed         | parse, print and parse again gives an equal value                 | gap #4     |
| PARI values, printed           | expected text from PARI's own test suite                          | gap #4     |
| R values to PARI               | round trip to the original R value; `gmp` for big integers        | gap #5     |
| PARI values to R               | round trip to the original R value; `gmp` for big integers        | gap #5     |
| GP functions called by name    | the same call written as GP text, one per argument signature      | gap #6     |
| Number fields and curves       | LMFDB entries for a fixed list of labels                          | gap #6     |
| Integer sequences              | OEIS b-files for a fixed list of A-numbers                        | gap #6     |
<!-- markdownlint-enable MD013 -->

## Objects

One row per object that outlives the call that made it. "Sequences" is
the test of its out-of-order use. The guard columns name the test, or say
why the guard cannot apply.

| Object                                  | Sequences | Fork   | Unwind | Owner  |
| --------------------------------------- | --------- | ------ | ------ | ------ |
| `zupari_gen` handle                     | gap #4    | gap #7 | gap #7 | gap #4 |
| PARI's own state: stack, signal handler | gap #4    | gap #7 | gap #7 | gap #7 |

## Limits

One row per limit the package enforces. "Straddled by" is the test of
`limit - 1`, `limit` and `limit + 1` on every path that reaches it.

| Limit                         | Unit          | Straddled by |
| ----------------------------- | ------------- | ------------ |
| `stack_max`                   | bytes         | gap #4       |
| R integer range               | integer value | gap #5       |
| whole doubles, `2^53`         | integer value | gap #5       |
| largest double                | real value    | gap #5       |
