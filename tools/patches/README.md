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
| `system`, `popen`, `fork` | `system()`, `extern()`, `externstr()`, `fileextern()`, `*.gz` and `*.Z` files, the pretty-printer, image viewers. No `fork()` | 0004; selftest "blocked", `test-secure.R` |
| `dlopen` | `install()` | 0004; selftest "blocked: install" |
| `getenv`, the Windows registry | `getenv()` in GP, and start-up | 0004; selftest "blocked: getenv". `GPHELP` and `GPDATADIR` are fixed texts in `paricfg.h` |
| `alarm` | `alarm()` in GP, which kills a process without a handler | 0004; selftest "blocked: alarm" |
| `signal`, `sigaction` | `pari_init()` and `pari_close()` replace R's handlers | not called that way: `bridge.c` uses `pari_init_opts()` and `pari_close_opts()`; selftest "the host's signal handlers" |
| `raise` | a blocked interrupt is raised again when the block ends | wanted: the bridge's handler is the one in place; selftest "interrupt: at any moment" |
| `setjmp`, `longjmp` | `iferr()` and its relatives; everything else goes to `cb_pari_err_recover` | `bridge.c`; selftest, errors and recovery. An interrupt jumps past `iferr()` to the bridge; selftest "interrupt", `test-interrupt.R` |
| a jump over a cleanup | a failed `realloc` left interrupts blocked for good, and so did any error in a blocked section that `iferr()` caught | 0006, 0022; selftest |
| an interrupt between two statements that belong together | dropping a local variable, replacing a value, and sorting or changing a list or a map. The user's own values were freed twice or lost elements | 0023, 0029; selftest "an interrupt leaves variables, lists and maps whole" |
| loops that cannot be interrupted | Unix handlers interrupt any loop outside a blocked section; Windows checks a flag in `new_chunk()`, which some loops do not reach for minutes | 0021; selftest "interrupt", also compiled to look for interrupts on Unix; `test-interrupt.R` |
| memory lost by an interrupt | a copy made for a variable or a list, and what the garbage collector was moving, of any size. The clones that an algorithm makes for itself, such as the relations of `bnfinit()`, are lost too, after an error as well: PARI cannot tell them from those it keeps | 0023, 0025; selftest "interrupted assignments", and "interrupt: at any moment" under LeakSanitizer. The clones: #21 |
| state kept after a stop | the number of digits stayed, and default(realprecision) then did nothing. The help that `addhelp()` changed stayed too, and the stack of locks was never freed. The caches for modular forms were freed and their pointers kept, so the next start read freed memory and the next stop freed it again | 0031; selftest "stop and start again after ..." under ASan and LeakSanitizer |
| unchecked `malloc` | none: every one is checked or goes through `pari_malloc()`. Two `strdup()` in `mingw.c` give the data directory, where `NULL` means none | nothing to do |
| out-of-memory | `pari_malloc()` raises `e_MEM`, caught like any error. Before PARI has its stack, raising it wrote to address 0 | 0016; `alloc-failure.yaml` fails each allocation in turn |
| memory leaked by an error | input buffers, a hint in the message of a stack overflow, and a list PARI kept when it closed. So were the copies of the garbage collector, the tables of `bnfinit()`, `bnrL1()`, `subgrouplist()` and the plots, and the lists of `plotdraw()`. Code that was being compiled was lost with every syntax error, and the text of `printf()` with every error in its format. Other `malloc`ed scratch is not proved free. Live blocks are held by a pointer to their middle, which valgrind calls "possibly lost" | 0011, 0025, 0032, 0028, 0029, 0030; selftest "errors leave no buffer behind", LeakSanitizer. `tools/ci/valgrind.supp` names them. `alloc-failure.yaml`, and valgrind over the R suite |
| reads out of bounds | one word past the end of an integer in FFT multiplication; `0x` without a digit; a string that ends in a backslash; the start of a plot, and its arcs, when it is copied; a helper of PARI called with other values than it expects; the checks of `znstar()`'s structure and of primality certificates. Others look only at the outer shape of a structure that the user typed: #22 | 0008, 0015, 0017, 0019, 0020, 0027; the replay under AddressSanitizer, selftest, `fuzz.yaml` |
| undefined behaviour | a pointer that wraps around for an absurd allocation, 0018; minus infinity converted to an integer in `bnfinit()`, 0024; a size that was not set, in `plotinit()`, 0026. Otherwise none reported over the whole replay, but for one thing: GP's interpreter calls functions through pointers of another type, `long` in place of `GEN`. That is PARI's design, for about 1,400 functions, and works wherever both have the size of a pointer and are passed alike, which R's platforms all do | the replay under UBSan. `tools/ci/ubsan.supp` suppresses clang's `function` check in PARI and nothing else |
| compiler warnings | `-Wpedantic` and `-Wstrict-prototypes` | 0009; `R CMD check` |
| C stack | PARI refuses to recurse past a limit it measures from `getrlimit()` at each entry. It does not know how much R has used, and does not look while it copies, prints or compares a deep value | 0010, for the measure itself; the bridge takes R's own figures; 0013; selftest "endless recursion", "deep values"; `test-stack.R` |
| PARI stack | `mmap` on Unix. On Windows the whole of `stack_max` was allocated at once | 0014 reserves it and commits what is used; selftest "memory of the largest stack" |
| reading and writing files | `read()`, `readvec()`, `readstr()`, `readbin()`, `write()`, `writebin()`, `fileopen()`, the log file, plots exported through a temporary file | 0012, and `secure`; selftest "blocked", `test-secure.R` |
| home directories | `~` and `~user` in a file name ask the password database | 0012; `test-secure.R`, `check-symbols.sh` |
| `GetFileAttributesA()` | compared with the wrong constant on Windows x64: every file exists | the code is compiled out, by 0012 |
| output with no one to take it | given to the host in pieces | 0001; the bridge collects it; `test-output.R` |
| `__DATE__` | in the version text | 0005; `check-symbols.sh` |
| clock, time zone, `getrusage` | timers, `strftime()` and the seed of nothing: PARI's random numbers start from a constant | harmless |
| `rand` and relatives | none: PARI has its own generator | `check-symbols.sh` |
| static state | one interpreter per process: the stack, variables, primes, defaults, random state. Shared by everything in the R session | by design. A forked child has a copy, `test-fork.R`. `zp_stop()` frees it all, `test-unload.R` |
<!-- markdownlint-enable MD013 -->

Not patched, and not a danger: messages that name a feature that is compiled
out, and `help` texts for it.
