# dvs alpha baseline: riscv-dv and scaling probes (Z3 4.15.4)

Measured 2026-11-30 on the launch combination, against the Z3 that Labs bundles.
All numbers are measured; "-" means not measured. Raw data, scripts and logs:
`build/dvs-text/baseline-z3/` (`results.tsv`, `probes/probes.tsv`, `tables.md`,
`analyze.py` makes the tables, `chain.sh` runs everything in order).

## Environment

| Item | Value |
|---|---|
| Verilator | `build/dvs-text/verilator-launch`: 800bd16e2 + `restruct-tests.patch` (the staged integ test renames) + `verilator-alpha-scope.patch` + `verilator-order-msg.patch` (`--version`: 5.055 devel rev v5.054-296-g800bd16e2). Configured as Labs: `--with-dv-solve=<prefix> --with-default-solver=dvs --with-solver='z3 --in'` |
| dv-solve | 0.6.0 (format 8): 46ae420 + `dv-solve-alpha-release.patch` + `dv-solve-order.patch`, built like `scripts/build.sh` (static, Release, CaDiCaL rel-3.0.1), prefix `build/dvs-text/dvs-launch-prefix` |
| SMT solver | Z3 4.15.4, the bundled build (`build/z3-recipe/inst-full/bin/z3`, first on PATH) |
| Host | 32 cores, 60 GB, gcc 13.3. Builds at `-j8`, everything under `ulimit -v 16000000` |
| Load | Other users' jobs ran throughout. Load average (1 min): 7-13 during the riscv-dv builds, 8-9 during the dvs runs, 2-18 during the SMT runs, 3-18 during the probes. Nothing of ours ran in parallel with a timing. Timings are indicative, not benchmark grade |
| riscv-dv | f557b89, rv32imc, UVM from `verilator-dvs-integ/riscv-dv-work/uvm`, the same 15 generator tests x seeds 1-3 as before |

Regression on this build: 393 passed, 46 skipped (the `_dvs` twins), 0 failed over
the randomization tests, plus 8/8 vltmt-only tests; dv-solve ctest 51/51
(`build/dvs-text/launch-notes.md`).

## Part 1: riscv-dv

dvs builds and runs **unmodified** riscv-dv. SMT still rejects it
(`Unsupported: Nested array element access in global constraint`,
`riscv_pmp_cfg.sv:106`), so the SMT image is built with patch P01
(`baseline/repro/scope/P01-riscv-dv-pmp-solve-before.patch`, removes 2 nested-array
`solve before` constraints). The W01 workaround is no longer needed. dvs built on
the same P01 source gives the same size (83.8 MB against 83.6 MB), so the build
comparison is not skewed by P01.

### Build

| | dvs (unmodified) | SMT (P01) | dvs / SMT |
|---|---:|---:|---:|
| verilate wall | 15.7-16.8 s (3 runs) | 10.1-11.4 s (3 runs) | 1.6x |
| verilate peak RSS | 0.83 GB | 0.64 GB | 1.3x |
| C++ compile `make -j8` wall | 80 s | 88 s | 0.9x (noise) |
| C++ compile CPU (user+sys) | 358 s | 321 s | 1.1x |
| peak RSS of one cc1plus | 3.26 GB | 2.91 GB | 1.1x |
| generated C++ (obj_dir *.cpp/*.h) | 83.6 MB, 361 .cpp | 56.5 MB, 265 .cpp | 1.5x |
| constraint text literals | 11.1 MB in 1,582 `VL_DVS_*` calls | 0.21 MB SMT-LIB in 425 hard/soft calls | |
| `randomize() with` function bodies | 198 | 27 | 7.3x |

dvs still emits a `randomize() with {}` into each subclass of the target class that
adds constraints or rand variables (riscv-dv's family classes, not its ~490 leaf
classes). Synthetic repro `repro/subclass-replication/run.sh K M [F]`: K subclasses,
M with-sites, F of the subclasses add constraints (F=0: all of them do). Verilate
and build with `--binary`:

| K x M (F) | dvs C++ | dvs with-bodies | SMT C++ | SMT with-bodies |
|---|---:|---:|---:|---:|
| 1 x 8 | 99 KB | 24 | 81 KB | 8 |
| 16 x 8 | 413 KB | 144 | 185 KB | 8 |
| 64 x 8 | 1.41 MB | 528 | 0.51 MB | 8 |
| 64 x 32 | 4.64 MB | 2112 | 0.58 MB | 32 |
| 64 x 8 (F=4, riscv-dv shape) | 451 KB | 48 | 468 KB | 8 |
| 64 x 32 (F=4) | 740 KB | 192 | 543 KB | 32 |

So a hierarchy where every subclass adds constraints still grows as sites x classes
(8x the SMT size at 64 x 32). Where only a few classes add constraints, dvs is
within 1.4x of SMT.

### Runs (15 tests x seeds 1-3, one generator run each)

Wall time includes run.py. "solve" is the sum of the solver call times from
`+verilator+solver+stats+<file>` (in `riscv-dv-run/<kind>/<test>/<seed>/solver-stats.txt`).

| test | dvs wall s | dvs solve s | SMT wall s | SMT solve s | wall ratio | solve ratio |
|---|---:|---:|---:|---:|---:|---:|
| arithmetic_basic | 0.25 | 0.110 | 28.0 | 27.6 | 112x | 250x |
| ebreak_debug_mode | 0.39 | 0.147 | 94.0 | 93.1 | 243x | 633x |
| ebreak | 0.39 | 0.148 | 94.9 | 94.0 | 245x | 633x |
| full_interrupt | 0.39 | 0.157 | 87.2 | 86.3 | 222x | 551x |
| hint_instr | 0.42 | 0.179 | 91.1 | 90.0 | 219x | 502x |
| illegal_instr | 0.40 | 0.162 | 79.0 | 78.3 | 196x | 483x |
| jump_stress | 0.17 | 0.044 | 18.4 | 18.0 | 110x | 407x |
| loop | 0.33 | 0.132 | 79.3 | 78.4 | 240x | 594x |
| mmu_stress | 0.47 | 0.152 | 118.3 | 117.0 | 250x | 770x |
| no_fence | 0.38 | 0.142 | 87.1 | 86.2 | 231x | 607x |
| non_compressed_instr | 0.33 | 0.101 | 90.3 | 89.4 | 276x | 883x |
| pmp | 0.39 | 0.155 | 84.2 | 83.3 | 214x | 536x |
| rand_instr | 0.40 | 0.160 | 79.2 | 78.4 | 198x | 491x |
| rand_jump | 0.28 | 0.094 | 43.7 | 43.2 | 158x | 458x |
| unaligned_load_store | 0.33 | 0.112 | 72.1 | 71.4 | 221x | 636x |
| **total (45 runs each)** | **15.9 s** | **6.0 s** | **3,440 s** | **3,404 s** | **216x** | **568x** |

- Both back-ends: 45/45 runs exit 0 and produce a program. No `%Warning`, no
  randomize() failure, no UVM_ERROR or UVM_FATAL. Every solver call succeeded
  (dvs 879,386 calls, SMT 1,060,472; none unsat or failed).
- dvs is 110-276x faster per test in wall time. Under SMT, 99% of the wall time is in
  z3. Under dvs, solving is about 40% of a 0.35 s run; the rest is the
  generator and run.py.
- Peak RSS per run: dvs 126-288 MB, SMT 140-392 MB (largest process; z3 included).
- The programs differ between back-ends and between z3 versions (different
  solutions for the same seed), so the call counts differ too. Program sizes are
  similar: 9,960-22,990 lines (dvs), 10,358-24,571 (SMT).

Slowest sites (summed over the 45 runs). A dvs site is the class or the
`randomize() with` call; an SMT site is the first constraint of the problem, so the
two lists name different lines for the same calls.

| dvs site | calls | total s | share | mean ms/call | max ms |
|---|---:|---:|---:|---:|---:|
| `riscv_instr_stream.sv:286` | 648,078 | 3.82 | 64% | 0.006 | 3.6 |
| `isa/riscv_instr.sv:222` | 38,369 | 0.83 | 14% | 0.022 | 0.4 |
| `riscv_loop_instr.sv:20` | 1,351 | 0.32 | 5% | 0.240 | 1.1 |
| `riscv_load_store_instr_lib.sv:79` | 113,554 | 0.32 | 5% | 0.003 | 0.2 |
| `riscv_instr_gen_config.sv:21` | 45 | 0.16 | 3% | 3.5 | 4.3 |

| SMT site | calls | total s | share | mean ms/call | max ms |
|---|---:|---:|---:|---:|---:|
| `isa/riscv_instr.sv:71` | 716,868 | 1,904 | 56% | 2.7 | 138 |
| `riscv_load_store_instr_lib.sv:80` | 127,243 | 823 | 24% | 6.5 | 551 |
| `isa/riscv_instr.sv:223` | 172,686 | 248 | 7% | 1.4 | 292 |
| `riscv_load_store_instr_lib.sv:331` | 11,848 | 127 | 4% | 10.7 | 352 |
| `riscv_loop_instr.sv:41` | 1,391 | 123 | 4% | 88 | 502 |

**Z3 version.** The same SMT image, seed 1 of the 15 tests, with z3 4.8.12
(`/usr/bin/z3`) took 955 s, and 1,116 s with 4.15.4: 4.15.4 is 1.17x slower
overall (0.87x to 1.47x per test; `results-z3-4.8.12.tsv`). Part of this is the load
and the different solutions per version, but the bundled Z3 is not faster than the
old one here.

## Part 2: scaling probes

Sources: `probes/gen.py` (one class per probe, sized by N) and `probes/run-probe.sh`.

Method:
- Each run calls randomize() repeatedly: up to 1000 calls, or 3 s with at least 3 calls, under a 300 s timeout.
- The probe checks every result in SV. "wrong" means randomize() returned 1 but the values break a constraint.
- "per call" is the mean excluding the first call; the first call is shown when it is more than 3x the mean.
- "make" includes compiling the Verilator runtime, which is about 2.2 s wall / 8 s CPU for any design.

| probe | N | dvs make s wall/CPU | dvs C++ | dvs per call | SMT make s wall/CPU | SMT C++ | SMT per call |
|---|---:|---|---:|---|---|---:|---|
| dyn_order `a[i] > a[i-1]`, 32-bit | 16 | 2.3/8.5 | 56 KB | 45 µs | 2.2/7.6 | 61 KB | 35 ms |
| | 256 | 2.3/8.5 | 56 KB | 2.9 ms | 2.3/7.9 | 61 KB | 1.36 s |
| | 512 | 2.2/8.2 | 56 KB | 7.2 ms | 2.2/7.6 | 61 KB | 4.3 s |
| | 1024 | 2.2/8.2 | 56 KB | 22 ms | 2.3/8.2 | 61 KB | 24 s |
| | 2048 | 2.3/8.5 | 56 KB | 75 ms | - | - | - |
| | 3072 | 2.2/8.3 | 56 KB | 166 ms | - | - | - |
| | 4064 | 2.3/8.4 | 56 KB | 276 ms | - | - | - |
| | 4080 | 2.2/8.3 | 56 KB | 281 ms | - | - | - |
| | 4095 | 2.3/8.4 | 56 KB | 291 ms | - | - | - |
| | 4096 | 2.2/8.2 | 56 KB | 275 ms (275 MB) | 2.2/7.4 | 61 KB | timeout 300 s |
| | 8192 | 2.2/8.4 | 56 KB | **3/3 fail, "past dv-solve's memory cap"** (1.0 s, 1.06 GB) | - | - | - |
| fixed_order (`a[N]`, same constraint) | 16 | 2.3/8.5 | 57 KB | 45 µs | 2.2/7.7 | 65 KB | 45 ms |
| | 256 | 2.3/8.5 | 56 KB | 3.0 ms | 2.3/7.8 | 59 KB | 25 s |
| | 512 | 2.2/8.3 | 56 KB | 7.3 ms | 2.1/7.3 | 59 KB | 129 s |
| | 1024 | 2.2/8.2 | 56 KB | 22 ms | 4.5/13.3 | 59 KB | timeout 300 s |
| | 2048 | 2.3/8.3 | 56 KB | 76 ms | - | - | - |
| | 4096 | 2.3/8.5 | 56 KB | 294 ms | 3.1/9.9 | 59 KB | timeout 300 s |
| dyn_sum `sum() with == 100N`, 8-bit | 16 | 2.2/8.4 | 56 KB | 48 µs | 2.3/7.9 | 61 KB | **584/584 fail (UNSAT)** |
| | 256 | 5.2/15.2 | 56 KB | 6.4 ms | 4.6/13.7 | 61 KB | **143/143 fail** |
| | 4096 | 2.2/8.3 | 56 KB | 368 ms | 2.2/7.6 | 61 KB | **627/627 fail** |
| dyn_unique `unique{a}`, 16-bit | 16 | 2.3/8.7 | 56 KB | 1 µs | 2.3/7.9 | 60 KB | 41 ms |
| | 256 | 3.6/14.2 | 56 KB | 67 µs | 2.3/8.0 | 60 KB | 7.0 s |
| | 4096 | 2.2/8.4 | 56 KB | 573 ms | 2.2/7.6 | 60 KB | **3/3 fail: z3 out of memory (15.5 GB), 38 s each** |
| fields: N fields, `f(i) < f(i+1)` | 16 | 2.2/8.3 | 59 KB | 16 µs | 2.2/7.3 | 66 KB | 10 ms |
| | 256 | 2.2/8.3 | 134 KB | 1.3 ms | 2.1/7.7 | 239 KB | 12.4 s |
| | 2048 | 9.3/23.4 | 708 KB | 42 ms | 12.2/32.5 | 1553 KB | timeout 300 s |
| objs_ind: `rand Item items[N]`, per-item constraints | 16 | 2.2/8.3 | 66 KB | 32 µs | 2.3/7.8 | 67 KB | 48 ms, **32/32 wrong** |
| | 256 | 2.2/8.2 | 66 KB | 3.1 ms | 2.1/7.2 | 67 KB | 21.7 s, **3/3 wrong** |
| | 4096 | 2.2/8.4 | 66 KB | **298/298 fail ("more than 4096 objects")** | 2.1/7.2 | 67 KB | timeout 300 s |
| objs: adds `items[i].x != items[i-1].x` | 16 | **verilate error (unsupported)** | - | - | 2.2/7.5 | 69 KB | 43 ms, **32/32 wrong** |
| | 256 | **verilate error** | - | - | 2.2/7.4 | 69 KB | 20 s, **3/3 wrong** |
| nest: N levels of `rand child`, `child.v > v`, via derived class | 4 | 2.3/8.6 | 81 KB | 4 µs | **verilate internal error** | - | - |
| | 16 | 2.2/8.7 | 171 KB | 19 µs | **internal error** | - | - |
| | 64 | 2.8/10.3 | 532 KB | 160 µs | **internal error** | - | - |
| wide_add `a+b==c`, W bits | 64 | 2.3/8.5 | 56 KB | 1 µs | 2.4/7.7 | 58 KB | 48 ms |
| | 128 | 2.2/8.2 | 56 KB | 352 µs | 2.2/7.1 | 59 KB | 71 ms |
| | 512 | 2.2/8.2 | 58 KB | 3.0 ms | 2.4/7.9 | 61 KB | 8.5 s |
| wide_mul `a*b==c`, b in [3:100] | 64 | 2.2/8.2 | 56 KB | 1 µs | 2.3/7.5 | 58 KB | 2.0 s |
| | 128 | 2.2/8.4 | 57 KB | 14 ms | 2.1/7.1 | 59 KB | 3.2 s |
| | 512 | 2.2/8.1 | 59 KB | 475 ms | 2.2/7.1 | 62 KB | 17.7 s |
| dist, N weighted values | 16 | 2.3/8.6 | 56 KB | 3 µs | 2.4/8.1 | 60 KB | 1.1 ms (1st 8.0 ms) |
| | 256 | 2.1/8.0 | 69 KB | 55 µs (1st 780 µs) | 2.1/7.0 | 105 KB | 2.8 ms (1st 9.7 ms) |
| | 4096 | 2.2/8.2 | 293 KB | 956 µs (1st 63 ms) | 2.2/7.5 | 827 KB | 40 ms |
| soft: N `soft f==i`, 1/3 overridden | 16 | 2.3/8.4 | 60 KB | 58 µs | 2.2/7.3 | 69 KB | 6.6 ms |
| | 256 | 2.2/8.2 | 146 KB | 13 ms | 2.2/7.7 | 264 KB | 854 ms |
| | 2048 | 4.1/17.4 | 811 KB | 839 ms | 8.5/25.8 | 1747 KB | timeout 300 s |
| solvebefore: chain of N-1 `solve before` | 16 | 2.3/8.4 | 61 KB | 2 µs | 2.2/7.5 | 70 KB | 62 ms |
| | 256 | 2.1/8.1 | 173 KB | 126 µs | 2.2/8.2 | 298 KB | 3.0 s |
| | 2048 | 4.3/16.9 | 1031 KB | 5.8 ms | 17.3/31.4 | 2036 KB | timeout 300 s |
| randc `randc bit [3:0] a[N]` | 16-4096 | 2.2-2.4/8.1-8.6 | 57-62 KB | ≤6 µs, **~all calls wrong** | 2.1-2.2/6.8-7.2 | 58-63 KB | ≤6 µs, **~all calls wrong** |

Where each side stands:
- **dvs is faster on every probe both back-ends solve**, by 37x (wide_mul 512) to
  over 100,000x: dist 4096 (42x), soft 256 (66x), wide_mul 512 (37x), wide_add 512
  (2,800x), dyn_order 1024 (1,100x), fields 256 (9,500x), solvebefore 256 (24,000x),
  dyn_unique 256 (100,000x).
- **SMT does not finish (300 s timeout)** where dvs takes 6 ms to 0.84 s: order
  chains from N=1024 (fixed) or 4096 (dynamic), fields, soft and solvebefore at 2048,
  and 4096 rand objects (where dvs also fails, on its object limit).
- **dvs fails where SMT does not** only on `items[i-1]` over an array of class handles
  (verilate error); SMT accepts it but its results are wrong.
- **Neither** cycles `randc` array elements.
- dvs C++ is 0.35-0.5x the SMT size for the large probes (fields, soft and
  solvebefore at 2048, dist at 4096). The SMT compiles of fields, soft and
  solvebefore at 2048 take 1.3-4x the dvs wall time.

## Cliffs and failures

Repro paths are relative to `build/dvs-text/baseline-z3/`. `repro/README.txt` has the
build lines. Status on the launch combination:

1. **Fixed: dvs internal error on riscv-dv** (`Can't locate varref scope`).
   `repro/scope/dvs_scope_with_member.sv` and `riscv_dv_shape.sv` build and run on
   both back-ends.
2. **dvs generated C++ still grows as with-sites x classes that add constraints**
   (table in Part 1). riscv-dv: 84 MB (1.5x SMT), compile CPU 1.1x SMT.
3. **Fixed up to ~4K: long ordering chains.** `a[i] > a[i-1]` solves on every call up
   to N=4096 (0.28-0.29 s, 275 MB per call). Time per call still grows about N².
   N=8192 fails on every call (1 s, 1.06 GB) with a warning that names the memory
   cap.
4. **dvs limit of 4096 objects.** An array of 4096 rand objects fails every call,
   with a clear message. `probes/src/objs_ind_4096.sv`.
5. **dvs does not support `items[i-1]`** on an array of class handles (verilate
   error). `repro/dvs-objs-prev/objs_16.sv`.
6. **dvs is slow on thousands of soft constraints and wide multiplies**: 2048 soft
   constraints 0.84 s per call, a 512-bit multiply 0.47 s per call. Correct, and
   SMT is slower on both (timeout and 17.7 s).
7. **SMT gives silently wrong results for arrays of rand objects** (the element
   class's own constraint is ignored, randomize() returns 1). Same with Z3 4.15.4.
   `repro/smt-objs/objs_smt.sv`.
8. **SMT reports a satisfiable `sum() with` as UNSAT** on every call. Same with
   4.15.4. `repro/smt-sum/dyn_sum_16.sv`.
9. **SMT internal error** (V3Scope.cpp:121) with nested rand child objects
   randomized through a derived class. Still there. `repro/nest-smt/smt_scope_derived_nested.sv`.
10. **Z3 4.15.4 runs out of memory** on `unique{a}` with 4096 elements (15.5 GB,
    38 s per call), and times out (300 s) on order chains from N=1024, and on field,
    soft and solve-before chains at 2048.
11. **Both back-ends: `randc` on unpacked array elements does not cycle.** Values
    repeat, identically on both back-ends, so the solver is not involved.
    `repro/randc-array/randc_arr.sv`.
12. Not re-tested, not solver related: a `dist` list of 4096 items on one source
    line hits Verilator's 40,000 preprocessor-token-per-line limit.

## What to expect

On riscv-dv (rv32imc, 15 tests x 3 seeds, unmodified for dvs) both back-ends
generated every program with no randomize() failures. dvs took 15.9 s in total
against 3,440 s with the bundled Z3 4.15.4: 110-276x faster per test, 216x overall,
and 568x in solver time alone. The build costs more with dvs: 1.5x the generated
C++, 1.6x the verilate time, about 1.1x the compile CPU and peak compiler memory.
On the probes, dvs is faster everywhere both solve. Its limits are ~4,096 ordered
array elements, 4,096 rand objects, `items[i-1]` on object arrays, and roughly N²
cost for thousands of soft constraints.

## Earlier measurement (z3 4.8.12, pre-fix builds)

The first baseline (2026-11-29, `build/dvs-text/baseline/`) used
`verilator-integ` (800bd16e2, before the scope and order fixes), dv-solve 0.5.0
and the system z3 4.8.12. riscv-dv needed the W01 workaround for dvs then. Its
results: runs 16.5 s (dvs) against 2,753 s (z3 4.8.12), 167x; generated C++ 310.6 MB
(dvs) against 56.5 MB, with 9,945 with-bodies; verilate 4.3x and compile CPU 2.4x
SMT; dvs failed `a[i] > a[i-1]` from N=4080. The subclass and chain fixes removed
the build blow-up and the chain failures. On the same SMT image, z3 4.8.12 is about
1.17x faster than 4.15.4, so the larger ratio now comes mostly from the newer Z3,
not from a faster dvs (dvs times are unchanged within noise).
