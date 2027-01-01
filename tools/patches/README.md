# Patches and audit

What was looked for in the vendored source of PARI 2.19.1, and who deals with
each finding. A patch states its reason and its test at the top of its file;
`import.sh` applies them in order. Line counts are of the subset in
`src/vendor/pari/`.

<!-- markdownlint-disable MD013 -->
| Looked for | Finding | Dealt with by |
| --- | --- | --- |
| `stdout`, `stderr`, `printf`, `puts` | the library's default streams, and debug output | 0001; `check-symbols.sh` |
| `stdin` | `input()`, prompts and file reading fall back to it | 0001; selftest "input" |
| `sprintf` | about 30 calls, and `%ld` given a 64-bit `long` on Windows | 0002; `check-symbols.sh`, the replay |
| `exit`, `_exit`, `abort` | `exit(1)` if no one recovers from an error; `_exit(3)` after five Ctrl-C on Windows. No `abort()` | 0003; `check-symbols.sh` |
| `system`, `popen`, `fork` | `system()`, `extern()`, `externstr()`, `fileextern()`, `*.gz` and `*.Z` files, the pretty-printer, image viewers. No `fork()` | 0004; selftest "blocked" |
| `dlopen` | `install()` | 0004; selftest "blocked: install" |
| `getenv`, the Windows registry | `getenv()` in GP, and start-up | 0004; selftest "blocked: getenv". `GPHELP` and `GPDATADIR` are fixed texts in `paricfg.h` |
| `alarm` | `alarm()` in GP, which kills a process without a handler | 0004; selftest "blocked: alarm" |
| `signal`, `sigaction` | `pari_init()` and `pari_close()` replace R's handlers | not called that way: `bridge.c` uses `pari_init_opts()` and `pari_close_opts()`; selftest "the host's signal handlers" |
| `raise` | a blocked interrupt is raised again when the block ends | wanted; Stage 5 tests it with R's handler |
| `setjmp`, `longjmp` | `iferr()` and its relatives; everything else goes to `cb_pari_err_recover` | `bridge.c`; selftest, errors and recovery. `iferr()` and interrupts: Stage 5 |
| a jump over a cleanup | a failed `realloc` left interrupts blocked for good | 0006; selftest |
| loops that cannot be interrupted | Unix handlers interrupt any loop outside a blocked section; Windows checks a flag in `new_chunk()` | Stage 5 |
| unchecked `malloc` | none: every one is checked or goes through `pari_malloc()`. Two `strdup()` in `mingw.c` give the data directory, where `NULL` means none | nothing to do |
| out-of-memory | `pari_malloc()` raises `e_MEM`, caught like any error | Stage 2 fails each allocation in turn |
| memory leaked by an error | input buffers, a hint in the message of a stack overflow, and a list PARI kept when it closed. Other `malloc`ed scratch is not proved free. Live blocks are held by a pointer to their middle, which valgrind calls "possibly lost" | 0011; selftest "errors leave no buffer behind", LeakSanitizer. `tools/ci/valgrind.supp` names the two blocks made at start-up. Stage 2, `alloc-failure` and valgrind |
| reads out of bounds | one word past the end of an integer in FFT multiplication | 0008; the replay under AddressSanitizer |
| undefined behaviour | none reported over the whole replay, but for one thing: GP's interpreter calls functions through pointers of another type, `long` in place of `GEN`. That is PARI's design, for about 1,400 functions, and works wherever both have the size of a pointer and are passed alike, which R's platforms all do | the replay under UBSan. `tools/ci/ubsan.supp` suppresses clang's `function` check in PARI and nothing else |
| compiler warnings | `-Wpedantic` and `-Wstrict-prototypes` | 0009; `R CMD check` |
| C stack | PARI refuses to recurse past a limit it measures from `getrlimit()` at each entry. It does not know how much R has used | 0010, for the measure itself; selftest "endless recursion"; Stage 2 sets it from R's own limit |
| PARI stack | `mmap` on Unix. On Windows the whole of `stack_max` is allocated at once | Stage 2, with `stack_max` |
| reading and writing files | `read()`, `readvec()`, `readstr()`, `readbin()`, `write()`, `writebin()`, `fileopen()`, the log file, plots exported through a temporary file | Stage 2 closes them, by `secure` and by patch |
| home directories | `~` and `~user` in a file name ask the password database | Stage 2, with files |
| `GetFileAttributesA()` | compared with the wrong constant on Windows x64: every file exists | 0007; selftest "name of a temporary file" |
| output with no one to take it | discarded while the host sets no stream | Stage 2 collects it |
| `__DATE__` | in the version text | 0005; `check-symbols.sh` |
| clock, time zone, `getrusage` | timers, `strftime()` and the seed of nothing: PARI's random numbers start from a constant | harmless |
| `rand` and relatives | none: PARI has its own generator | `check-symbols.sh` |
| static state | one interpreter per process: the stack, variables, primes, defaults, random state. Shared by everything in the R session | by design; `fork()` and unloading are Stage 5's |
<!-- markdownlint-enable MD013 -->

Not patched, and not a danger: messages that name a feature that is compiled
out, and `help` texts for it.
