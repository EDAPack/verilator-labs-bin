# dv-solve engine choice (routing): findings and fix design

Date: 2026-11-27. dv-solve at 949aa20 (`labs-randc-fixes` HEAD, committed). origin/main
(723b4cd) is 4 commits behind it. Those 4 commits touch search, prop templates and
compile only, not `dvs_engine.c`, `dvs_shape.c`, `dvs_handle.c` or the smt2 routing.
Nothing here is implemented in a shared tree. All builds and runs used a private clone.
Supporting files are in `docs/plan/dvs-engine-choice/`.

## Summary

1. **The 4-21x simbench gap is mostly an artifact of which entry path is measured.**
   simbench `dvs-standalone` replays the session through the **SMT-LIB front end in
   default mode**. Every Verilator session declares `(set-logic QF_ABV)`, and the front
   end sends every QF_ABV check-sat to bit-blast (`smt2_frontend.c:6050`), even though
   no array is used. If that rule were removed, the next rule would do the same: a
   seeded QF_BV check-sat goes to bit-blast as a "seeded sample" (`:6129`). So all 100
   benches answer 100% on bit-blast in default mode (measured: every default-mode run
   reports "N of N answered on bitblast"). There is no shape heuristic involved. The
   logic rule fires first.
2. **Verilator `--solver-dvs` (handle/parts path) routes differently.** It uses
   `dvs_engine_compile` AUTO: CDCL, plus a static shape rule, plus a sticky take-over
   when a work budget runs out. On that path the "losing" benches (mul_div_64,
   addr_map_64, soc_addr_map_32/40, soc_mem_map, bus_transaction) already run on CDCL,
   at about `--engine cdcl` speed with entropy about 1.0. This was measured at HEAD
   through `dvs_handle_new`/`dvs_randomize`, and it agrees with the 11-11 native capture
   study.
3. **Why bit-blast's entropy is low.** For memmap-style chains (`end == base + size`,
   `end_k <= base_{k+1}`), every call does a seeded fresh SAT search and then a
   single-bit flip sweep. The SAT search returns nearly the same model each time.
   Single-bit flips cannot move coupled bits, because any change to a base must also
   change its end. Result on addr_map_64: **2 distinct values per field in 210 calls**
   (entropy 0.13), at 2.6 ms per call.
4. **"Always CDCL" is not the answer.**
   - On the SMT-lowered problems CDCL is 5-3800x worse on countones, unique_32/64,
     nqueens_8, packed_struct, signed_mix and others.
   - It hangs on shift_width: more than 150 s for 12 calls in `api-cache`.
   - It leaves a field stuck at a single value on ahb_burst (`hburst`) and dma_desc
     (`chain`).
   - Over 94 benches, geometric-mean time per call is: all-bitblast 13.4 us, all-CDCL
     14.6 us, today's handle AUTO 12.6 us, per-bench best engine 7.8 us. Today's AUTO
     is more than 2x off the best engine on 19 benches.
5. **Today's handle AUTO rule has two defects.**
   - (a) The take-over moves a context to bit-blast for good after **one** call runs
     over its budget, without checking that bit-blast is cheaper or as good.
     memmap_tight_32 moves after 27 calls: 14.5 ms and entropy 0.34, against CDCL's
     2.9 ms and 1.0.
   - (b) The static shape thresholds miss in both directions:
     - nonoverlap_regions_8 is routed to bit-blast as a "bit-network" (3.9 ms against
       CDCL's 0.7 ms).
     - unsigned_ops (453 vs 5.8 us), nqueens_8, unique_* and unpacked_2d stay on CDCL
       when bit-blast is 4-65x faster.
6. **Proposed fix:** one shared, deterministic routing rule in the library:
   - Hard constraints come first.
   - Then a static prior.
   - Then a per-shape trial measured in work counts: try both engines on a few calls,
     keep bit-blast only if its estimated cost is at most half of CDCL's and its trial
     models are distinct.
   - The SMT front end's default mode uses this rule for seeded, array-free sessions,
     in place of the logic and seeded-sample rules.

   Details are below.

## How routing works today (per path)

All line numbers are at 949aa20.

### (a) Handle / buffer path: `dvs_randomize`, `dvs_randomize_parts` (Verilator `--solver-dvs`)

- Verilator side: `verilated_solver_dvs.cpp:131` calls `dvs_handle_new(image)`. Calls
  go through `dvs_randomize*` (`:165`, `:174`, `:184`) or `dvs_randomize_parts` (`:404`).
  Parts build their handles with `dvs_handle_new` as well (`dvs_parts.c:381`).
- `dvs_handle.c`:
  - `h->engine` defaults to AUTO.
  - The `DV_ENGINE` environment variable forces an engine (`:142-146`).
  - `cdcl_only` is set when the problem has STATE, RANDC or order variables, softs or
    dists (`:111-115`).
  - `handle_open` (`:218-238`) creates `dvs_solver_new` and calls
    `dvs_solver_set_engine(h->engine)` and then `dvs_solver_compile`.
- `dvs_compile.c:4734-4736`: `dvs_engine_compile(ctx, p, _solver_compile(...))`. The
  CDCL compile always runs.
- `dvs_engine.c:110-139`, `dvs_engine_compile`, decides in this order:
  1. The preference is CDCL: stay on CDCL.
  2. `_needs_cdcl` (`:64-75`) finds softs, dists, STATE, RANDC, order or width > 64:
     CDCL.
  3. Otherwise bit-blast if `rc > 0` (the CDCL compile is incomplete) or if
     `dvs_shape_route_rand` (`dvs_shape.c:325-342`) names a reason:
     - `n_bitvar >= 3`: "bit-network".
     - `n_arith >= 4 && n_arith > 2*n_cmp && max_width <= 8`: "sum".
     - `8 <= n_alldiff_loose <= 64`: "all-different".
  4. Otherwise CDCL.
- `dvs_engine.c:202-213` and `dvs_search.c:4388-4391` (take-over): a movable CDCL solve
  gets `work_budget = 2e6 + 1e5*n_vars` for each solve. On `DVS_SOLVE_TIMEOUT`,
  `dvs_engine_take_over` (`:215-220`) sets `eng = BITBLAST` **for the life of the
  context**.
- The handle keeps its context across calls. The decision lasts until recompile, and
  it is exported in the handle state (`dvs_handle.c:434`).
- The Python API (`ctx.py:133`) and DPI (`dvs_dpi.c:119`) also use `dvs_solver_new`,
  so they get AUTO as well. `docs/site/concepts/engines.md` says "The Python, C and DPI
  APIs always use the CDCL engine". That is stale.

### (b) SMT-LIB front end (`dv-solve-smt2`, `smt2_frontend.c`)

`_cmd_check_sat_body` (from `:6300`):

- **Default mode** (no `--mode`), in order:
  1. `needs_bitblast` (set at parse time):
     - wide-var > 64 (`:230`)
     - wide-arith (`:512`; the helper says >= 64 but callers pass only > 64)
     - wide-const, sext64, flush failure
     - this overrides `DV_ENGINE=cdcl`
  2. `_engine_is_bitblast` (`:6032-6053`): `needs_bitblast`, `shape_bb`, `qfbv_bb`, then
     `DV_ENGINE`, then **logic: QF_UFBV, QF_ABV or QF_AUFBV goes to bit-blast**
     (`:6050`). **Verilator always declares QF_ABV, so every Verilator check-sat stops
     here.**
  3. `_route_qfbv` (`:6114-6138`; it returns early when step 2 already chose
     bit-blast): `dvs_shape_route` (the circuit rule: any `*` `/` `%`, or
     bit+arith >= 3*cmp), then **seeded sample**: `seed_given && seed` goes to
     bit-blast (`:6129`).
  4. On CDCL: a work budget of `SMT2_QFBV_CDCL_WORK` = 1.05e6 (`:6654-6664`). When it
     runs out, the call escalates to bit-blast. This applies to that call only.
     Nothing is kept across `(reset)`.
  5. Bit-blast (`_check_sat_bitblast`, `:5603`): `dvs_bbsolver_check` with presim
     (default mode, `:5670`).
- **`--mode=verilator`** (`:6376-6420`):
  - It tries CDCL first, with a probe of `SMT2_PROBE_WORK` = 2e6 per exact-instance
    fingerprint, and the result is sticky (`cdcl_route`).
  - Learning per shape (`_shape_wants_bitblast` / `_shape_record`, `:6150-6210`): once
    CDCL's estimated cost averages more than 3 ms on a shape, it tries bit-blast for 2
    instances and keeps bit-blast only if it is at least 2x cheaper.
  - Cost comes from deterministic counts (`_check_sat_cost_ns`, `:6214-6240`). No wall
    clock is used.
  - `needs_bitblast` and enumeration override all of this.
- simbench's `vlt-dvs-solver` and `dvs-standalone` configs use **no mode flag**
  (`bench/simbench/src/dv_solve_simbench/share/configs.yaml:41-55`). So they get the
  default-mode rules, which means all bit-blast.

### (c) C API / `bench_vlt_replay --passes api-cache`

- `tests/c/bench_vlt_replay.c:303,320`: the text pass runs the real front end, in the
  capture's mode, and records `cp->bitblast = fe->bb_model_valid`, the engine the front
  end answered on.
- `answer()` (`:943-976`) replays that choice:
  - bit-blast calls `dvs_bbsolver_new`, then `check`, then `resample` on a reused
    context;
  - CDCL calls `dvs_solver_new` and `set_engine(CDCL)` (`:833-835`) and solves with
    `fair_pick=1` and `max_conflicts=10000`, with no work budget (`:877-886`).
- `--engine X` sets `DV_ENGINE` (`:2079-2087`). That changes the front end's choice,
  which the api pass then replays.
- So **api-cache measures the SMT front end's routing**, not `dvs_engine_compile`'s.
  Caveat: api-cache CDCL always uses `fair_pick=1`, which the default-mode front end
  does not. That is why shift_width hangs under `--engine cdcl` in api-cache but takes
  27 us in the text pass.

**Which path the simbench numbers exercise:** path (b) in default mode, replayed by (c).
So: 100% bit-blast by default, and about 100% CDCL with `--engine cdcl`. The Verilator
`--solver-dvs` path does **not** route the same way: it uses (a).

## Evidence (tables)

### Commands to reproduce

These are run in a private clone. Never run them in the shared tree.

```
S=<scratch>/dvs-engine
git clone /packets/edapack/verilator-labs-bin/packages/dv-solve $S && cd $S
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DPACKAGES_DIR=/packets/edapack/verilator-labs-bin/packages
cmake --build build -j8 --target bench_vlt_replay dv-solve-smt2 dvs_capture_replay > build.log 2>&1
env -u LD_LIBRARY_PATH build/bench_vlt_replay --build-info   # optimized=1 asan=0
# sessions (100 benches) from the 11-13 simbench run, decompressed:
SD=/home/mballance/projects/packets/verilator-dvs-integ/dv-solve/bench/simbench/out-2026-11-13/sessions/dvs-standalone
mkdir sessions; for f in $SD/*.smt2.gz; do gunzip -c $f > sessions/$(basename $f .gz); done
# path (b)/(c), default vs cdcl (serial, ulimit -v 16000000):
bench_vlt_replay sessions/B.smt2 --reps 5 --passes api-cache --mode default --calls 210 --warmup 10 --quality [--engine cdcl]
# path (a) handle AUTO vs forced (needs docs/plan/dvs-engine-choice/diag.patch, built into build-diag/):
DVS_ROUTE_LOG=1 BVR_HANDLE_ENGINE=auto|cdcl|bitblast build-diag/bench_vlt_replay sessions/B.smt2 \
    --reps 3 --passes buffer --no-lift --mode default --calls 210 --warmup 10 --quality
```

The drivers are `docs/plan/dvs-engine-choice/run_all.sh` and `run_buf.sh`. Copy them
into the clone root, because they use `$(dirname $0)`. The tables come from `parse.py`
and `parse_buf.py`. The raw logs are in `logs.tgz`.

The diagnostic patch (`diag.patch`) adds two things:
- `BVR_HANDLE_ENGINE` in `pass_buffer`, which leaves the handle on AUTO or forces an
  engine.
- `DVS_ROUTE_LOG`, a stderr line per `dvs_engine_compile` decision giving the reason
  and the shape counts, plus one per take-over.

It is not for merging.

### Losing benches: path (b)/(c) api-cache, default vs `--engine cdcl` (HEAD, 5 reps)

| bench | default engine (why) | default us / min-ent | cdcl us / min-ent |
|---|---|---:|---:|
| arith.mul_div_64 | bit-blast 211/211 (logic QF_ABV) | 294.5 / 1.00 | 8.1 / 1.00 |
| memmap.memmap_tight_32 | bit-blast (logic) | 14,236 / 0.21 | 2,929 / 1.00 (1 escalated) |
| memmap.addr_map_64 | bit-blast (logic) | 2,589 / 0.13 | 132 / 1.00 |
| memmap.soc_addr_map_40 | bit-blast (logic) | 2,227 / 0.13 | 131 / 1.00 |
| memmap.soc_addr_map_32 | bit-blast (logic) | 1,621 / 0.15 | 135 / 1.00 |
| memmap.soc_mem_map | bit-blast (logic) | 502 / 0.26 | 50 / 0.995 |
| memmap.nonoverlap_regions_8 | bit-blast (logic) | 4,000 / 0.71 | 494 / 0.99 |
| scenario.bus_transaction | bit-blast (logic) | 64 / 0.26 | 4.9 / 0.26 |
| array.array_sum | bit-blast (logic) | 170 / 0.72 | 15.4 / 0.96 |
| array.sum_partition | bit-blast (logic) | 407 / 0.73 | 39 / 0.82 |

These agree with `docs/perf/perf_status_2026-11-06.md`. On addr_map_64, the default
run's per-field output shows `r*_base` and `r*_size` with **2 distinct values in 210
calls**.

### The other direction: CDCL much worse on path (b)/(c)

| bench | default (bit-blast) us | cdcl us | note |
|---|---:|---:|---|
| arith.countones | 7.8 | 30,125 | entropy 0.99 → 0.74 |
| arith.shift_width | 6.4 | hang (>150 s for 12 calls) | api-cache CDCL is fair_pick and has no budget |
| hard.unique_64 | 213 | 5,906 | |
| construct.packed_struct | 3.1 | 72 | entropy 0.97 → 0.70 |
| hard.nqueens_8 | 43.5 | 707 | |
| array.unique_32 | 81 | 986 | |
| construct.signed_mix | 8.2 | 92 | |
| construct.inside_ranges / xor_parity | 6.8 / 9.7 | 50 / 71 | |
| dist.dist_if | 25.9 | 146 | |
| scenario.ahb_burst, dma_desc | 15.9, 140 | 18.6, 19.8 | **CDCL: one field stuck** (`hburst`, `chain`) |

The full 100-bench table is `docs/plan/dvs-engine-choice/table_smt2_default_vs_cdcl.md`.
The api-cache default column shows bit-blast for every bench. The soft, dist and randc
benches are "mix", because their extra check-sats go to CDCL.

### Path (a): handle AUTO vs forced engines (HEAD, SMT-rebuilt problems, `--no-lift`)

The full table is `docs/plan/dvs-engine-choice/table_handle_auto_cdcl_bb.md`. It covers
94 usable benches; 6 dist and soft benches error in the buffer pass. Policy totals use
cdcl = timeout for shift_width:

| policy | geomean us/call | sum us/call | benches >2x off the best engine |
|---|---:|---:|---:|
| all bit-blast (≈ today's SMT default) | 13.4 | 27,870 | 22 |
| all CDCL | 14.6 | 593,221 | 24 |
| handle AUTO today | 12.6 | 35,638 | 19 |
| best engine per bench (upper bound of a measured trial) | 7.8 | 5,095 | 0 |

Where handle AUTO is wrong today, and why:

| bench | AUTO picks (rule) | AUTO us / ent | cdcl us / ent | bb us / ent |
|---|---|---:|---:|---:|
| memmap.memmap_tight_32 | take-over after call 27 | 14,493 / 0.34 | 2,879 / 1.00 | 14,571 / 0.21 |
| memmap.nonoverlap_regions_8 | bb "bit-network" (bitvar 64, arith 136, cmp 152) | 3,939 / 0.71 | 704 / 0.99 | 3,930 / 0.71 |
| scenario.dma_desc | bb "bit-network" (5/5/10) | 143 / 0.09 | 14 / **stuck** | 141 / 0.09 |
| arith.countones | take-over after 73 CDCL calls | 897 / 0.91 | 2,681 / 0.67 | 7.7 / 0.99 |
| arith.shift_width | take-over | 1,022 / 0.51 | hang | 6.1 / 0.51 |
| arith.unsigned_ops | cdcl (no rule fires; 1/1/3) | 453 / 0.99 | 453 | 5.8 / 0.99 |
| hard.unique_64 / array.unique_32 / unique_16 | cdcl (all-different rule misses: SMT `distinct` is lowered pairwise, `n_alldiff_loose`=0) | 11,414 / 1,196 / 70 | same | 176 / 67 / 18 |
| hard.nqueens_8 | cdcl ("sum" needs max_width <= 8; SMT gives 32) | 524 | 521 | 53 |
| array.unpacked_2d, construct.signed_mix, control.implication_chain_8, hard.sudoku_4x4 | cdcl | 46, 20, 27, 30 | same | 9, 8, 9, 14 |

Where AUTO is right, against all-bit-blast: mul_div_64 6.3, addr_map_64 119, soc_*
118-122, soc_mem_map 42, bus_transaction 3.9, array_sum 12.7, sum_partition 35, all
with entropy about 1. The "bit-network" rule pays on redops, array_reduction,
inside_ranges, dist_if, ddr5_timing(_full), riscv_instr_mem, usb_pkt and axi4_burst
(2-5x).

Caveat: these problems are rebuilt from SMT-LIB, not from Verilator's native image.
- The native image keeps `AllDiffSpec`, so the all-different rule fires natively.
- It keeps narrow widths.
- It makes per-call state STATE variables, and STATE means `cdcl_only`, so CDCL.

The 11-11 native capture study
(`/home/mballance/projects/packets/verilator-dvs-integ/docs/design/simbench/engines/engines-all.txt`)
found default ≈ cdcl on every memmap bench, including memmap_tight_32 at 2.24 ms. It
also found AUTO already on bit-blast for unique_16/32/64, nqueens_8, sum_with and
sum_partition. Those captures are DVSCAP1 and the HEAD replayer rejects them, so the
native result for memmap_tight_32 is not re-verified at HEAD. See Open questions.

## Root cause

1. **simbench gap: a static logic rule, not a shape heuristic.**
   - `QF_ABV` goes to bit-blast (`smt2_frontend.c:6050`). The rule was written for
     yosys-smtbmc BMC dialects, but it applies to Verilator's array-free
     randomization sessions.
   - Behind it, the seeded-sample rule (`:6129`) routes every seeded QF_BV call to
     bit-blast. Its rationale is uniformity: CDCL skews orderings. The data contradicts
     that for coupled arithmetic.
   - No feature support forces bit-blast here. `--engine cdcl` answers all of these
     benches on CDCL with no `needs_bitblast` (mul_div_64's 64-bit `bvmul` compiles on
     CDCL).
2. **Low bit-blast entropy.**
   - `dvs_bbsolver_resample` → `_fresh_base` (`dvs_bbsolver.c:5399-5426`). The
     sampler chain (popcount, unique, sort, div, enum) does not apply. Presim is
     inexact. So it falls through to `_sat_fresh`, a seeded SAT search that costs ms
     on 33-64-bit adder chains, and then to `_diversify` (single-bit flips).
   - The SAT solver's phase heuristics return nearly the same base model on every
     seed.
   - Under `end == base + size` and `end_k <= base_{k+1}`, no single-bit flip of one
     field keeps the model valid, so every flip is rejected.
   - Result: about 2 models in 210 calls. This is the "witness-based draws" limit in
     `docs/site/internals/randomization.md:359-361`.
3. **Handle AUTO: a sticky, unverified take-over, and an over-fitted shape rule.**
   - A single solve over budget (`2e6 + 1e5*n_vars` work) moves the context to
     bit-blast for good (`dvs_engine.c:215`). Nothing checks that bit-blast is cheaper
     or samples well.
   - The `route_rand` thresholds were fitted on native shapes. They see only operator
     counts, so they cannot tell address arithmetic with bit masks (nonoverlap,
     dma_desc) from bit networks. On SMT-lowered problems they miss all-different and
     narrow sums.
4. **Two rule sets.** The front end (default and verilator modes) and the library
   (`dvs_engine.c`) each have their own rules, thresholds and cost notions. The same
   constraints route differently depending on the entry path, and the CI benchmark
   measures the path Verilator `--solver-dvs` does not use.

## Proposed rule + code sites

The rule is deterministic, and only work counts decide. It lives in one place, the
library, and both the handle path and the SMT front end use it.

**R0. Hard constraints (unchanged).**
- Bit-blast when the problem needs it:
  - width > 64,
  - CDCL-unsound lowering (`needs_bitblast`),
  - an incomplete CDCL compile (`rc > 0`),
  - real array or UF use.
- CDCL when bit-blast cannot honour the problem: STATE, RANDC, order, soft, dist,
  pins/exclude/checkpoint (`_needs_cdcl`, `dvs_engine_need_cdcl`).

**R1. Static prior: which engine to try first.** Use `dvs_shape_route_rand`, with these
changes:
- **No bit-network when the arithmetic dominates:** `n_bitvar >= 3 && n_arith < 2*n_bitvar`.
  This keeps nonoverlap_regions_8 on CDCL and dma_desc on bit-blast.
  - Caveat: it is fitted on 2 benches; the trial (R2) is the real safety net.
- **All-different:** also count cliques of pairwise `!=` and `distinct`, so that
  SMT-lowered uniqueness matches native `AllDiffSpec`.
  - Alternative: have the front end lower `distinct` to `AllDiffSpec`.
- **Sum:** use effective width (from the declared bounds), not `max_width`, so that
  32-bit SV ints with small ranges count.
- **No `n_mul` route for randomization.** CDCL samples products well (mul_div_64:
  6.3 us against 298 us).

**R2. A trial per shape, measured in work, replacing the sticky take-over.**
- Keep, per context (handle) and per shape fingerprint (front end), the counts below.
  - **Cost model.** Move `_check_sat_cost_ns` (`smt2_frontend.c:6214-6240`) into the
    library (`dvs_engine.c`). It estimates cost from counts: CDCL fires and conflicts,
    bit-blast clauses, SAT ticks and polls, AIG visits. The weights are already
    calibrated in `tests/perf/route_calib.py`.
  - **Per-engine totals.** Keep `{cdcl_n, cdcl_cost, bb_n, bb_cost, state}`.
- On the prior engine, after `N=2` calls, start a trial when one of these holds:
  - the mean cost exceeds `T_TRIAL`, about 50 us-equivalent, so about 2.6e3 work
    units. This is much lower than the front end's 3 ms, because per-call costs here
    are 1-1000 us;
  - **or** a call runs out of the per-call budget. Today's budget is
    `2e6 + 1e5*n_vars`. That call is answered on the other engine, as now.
- The trial runs `K=2` calls on the other engine.
- Adopt the other engine only if **both** of these hold:
  - its mean cost is at most 0.5x the current one;
  - **quality guard:** its K trial models are pairwise distinct on the randomized
    variables, and no variable that took more than one value under the first engine
    collapsed to one value.
- Otherwise go back to the first engine and mark the shape settled.
- Settled shapes do not retry. A recompile (stale handle) resets the record. Export it
  in handle state as today (`dvs_handle.c:396,434`).
- Bound on the extra cost: K calls on the slower engine, once per shape. On
  memmap-like shapes that is about 2 × 2.5 ms, paid once.

**R3. SMT front end default mode.**
- In `_engine_is_bitblast` (`smt2_frontend.c:6050`), apply the logic rule only when an
  array sort or a UF is actually used (`fe->n_anodes > 0` or a UF is declared). An
  array-free QF_ABV session is QF_BV.
- In `_route_qfbv` (`:6124-6130`), for a seeded session (`seed_given`), call
  `dvs_shape_route_rand` (R1) in place of `dvs_shape_route` + "seeded sample". Unseeded
  one-shot QF_BV keeps the circuit rule and the 20 ms budget, so tier1/2/3 and fwhdl
  are unaffected.
- Keep R2's per-shape record across `(reset)` for seeded sessions. The front end
  already has `shape_tab` and `_shape_record` (`:6150-6210`, verilator mode only):
  enable it for seeded default-mode sessions and drive it with the library's cost
  model, so the two paths share one rule.
- Longer term: compile seeded randomization check-sats into an AUTO `dvs_ctx` and let
  `dvs_engine_compile` decide, so the front end has no rule of its own.

**Code sites:**
- `src/c/dvs_engine.c`: `dvs_engine_compile` (prior), `dvs_engine_solve` and
  `dvs_engine_take_over` (replace them with trial bookkeeping), the cost model.
- `src/c/dvs_shape.c:325` (`route_rand` changes), plus the pairwise-distinct and
  effective-width counts in `dvs_shape_compute`.
- `src/c/smt2/smt2_frontend.c:6032-6053`, `:6114-6138`, `:6150-6240`.
- `src/c/dvs_handle.c`: state export of the trial record.
- `tests/c/bench_vlt_replay.c`: make api-cache's CDCL `fair_pick` match the front end
  (or document the difference). Add a pass that leaves handles on AUTO, as
  `BVR_HANDLE_ENGINE=auto` does in `diag.patch`, so CI measures the `--solver-dvs`
  routing.
- Docs: `docs/site/concepts/engines.md` (the API engine claim and the QF_ABV row).
  `src/c/dv_solve.h:183-199` needs a note on the trial.

**Risks:**
- The logic-rule change could move yosys-smtbmc QF_ABV files that use no arrays. Those
  are BMC circuits; the circuit rule and the 20 ms CDCL budget still send them to
  bit-blast, but tier2/tier3 must confirm.
- Seeded one-shot QF_BV users who relied on bit-blast sampling would see CDCL samples.
- CDCL's stuck-field defect (ahb_burst `hburst`, dma_desc `chain`, apb_xfer on both
  engines) needs separate investigation before more traffic moves to CDCL. The quality
  guard only protects the switch.
- The trial uses a rough work-to-ns model across engines. Its ratios are calibrated,
  but recalibrate with route_calib if bit-blast internals change.
- Determinism: the decision depends only on counts and seeds. Keep the existing
  `test_vlt_route_determinism`.
- The bit-blast presim thread race (`docs/deterministic_routing_plan.md:105`) still
  makes which bit-blast model comes back depend on timing. R2's quality guard reads
  those models, so presim must be made deterministic, or turned off for trial calls,
  first.

## Validation plan

1. Unit tests in `tests/unit` (pytest `-n 4 --deselect tests/unit/test_thrash_memory.py`):
   - trial adoption on a countones-like shape;
   - rejection on a memmap chain (CDCL cheaper);
   - the quality-guard veto (bit-blast returns repeated models);
   - settled shapes never retrying;
   - determinism: the same seeds give the same engine sequence under `taskset` and
     load.
2. Run both sweeps again, serially: `run_all.sh` (api-cache default) and `run_buf.sh`
   (handle AUTO). Targets:
   - geomean within 1.2x of the per-bench best (7.8 us), against 12.6-13.4 us today;
   - no bench more than 2x off the best, except one-time trial cost;
   - mul_div_64, addr_map_64, soc_*, soc_mem_map at about the `--engine cdcl` numbers,
     with min entropy at least 0.99;
   - no new stuck or invalid fields.
3. The simbench `dvs-standalone` matrix against xezim (README section 6), and a native
   `vlt-dvs-native-replay` run with fresh DVSCAP captures (Verilator `--solver-dvs`).
4. The one-shot suites (tier1/tier2/tier3 and fwhdl-core), unchanged on unseeded input.
   Check QF_ABV/QF_UFBV BMC fixtures for engine and time.
5. `tests/uniformity` and `tests/formal/sample_quality.py` on the benches that change
   engine.

## Open questions

- **memmap_tight_32 is slow even on CDCL** (2.9 ms against xezim's 0.89 ms), so it is
  not a routing issue.
  - It has 12 sorted sizes (`r_k_size <= r_{k+1}_size`), each in [1 MiB, 32 MiB],
    with an exact total `s0to10 + r11_size == 192 MiB` through a chain of prefix sums,
    plus the base/end chain.
  - Hypothesis: interval propagation handles each constraint separately. It cannot
    derive the combined bound `r_k_size <= (total - sum_{<k}) / (12 - k)` from the
    sort order and the sum together. A uniform decision on an early size often leaves
    the tail infeasible, which shows up only at the last variables, so there are many
    conflicts and restarts. Rare seeds run past the take-over budget, which is why the
    handle path moves to bit-blast after 27 calls.
  - Next step: per-call conflict and work histogram (`DV_LCG_STATS` or
    `ctx->conflict_count` per call). Then try a sorted-sum propagator, or decide the
    sizes in sort order (draw from the bound that leaves the rest feasible).
- Is memmap_tight_32's take-over on the native image at HEAD real? The 11-11 native
  study said default = CDCL. Possible causes:
  - `1fa2cb4` (11-12, handles restart every 100 conflicts);
  - the wider SMT lowering (33-bit plus prefix-sum variables) in this proxy.

  Needs a native capture at HEAD.
- unsigned_ops on the handle path is 453 us on CDCL, against 33 us for api-cache CDCL
  on the same problem. Handle CDCL options (restart cadence or fair pick) may differ.
  Worth a look apart from routing.
- In the SMT default mode, dist benches answer on bit-blast, which drops `dist`
  weights. Check whether Verilator with the solver sampler sends weights the solver
  must honour. If it does, that is a distribution bug today, beyond the speed issue.
- Should simbench `dvs-standalone` and `vlt-dvs-solver` pass `--mode=verilator`?
  Verilator-mode routing is already CDCL-first with learning per shape. Or does R3 make
  the default mode right for Verilator sessions?

## Status / next steps

- [x] Routing mapped on all three paths, with citations above.
- [x] Full 100-session sweep: api-cache default vs `--engine cdcl` (5 reps). Handle
      AUTO, cdcl and bitblast (3 reps). Tables and logs are in `docs/plan/dvs-engine-choice/`.
- [x] Root cause found (logic rule; sticky take-over; shape misses; bit-blast resample
      clustering).
- [ ] Decide between R3 alone (a small front-end change, which closes the simbench gap)
      and R1+R2+R3 (one shared rule).
- [ ] Implement in a feature branch of dv-solve, not in the shared `labs-randc-fixes`
      tree. Order: R3 first (small, high value), then the R2 trial, then the R1 tweaks.
- [ ] Capture native DVSCAP at HEAD for memmap_tight_32, unique_* and countones to check
      the handle-path proxy.
- [ ] Look into CDCL stuck fields (ahb_burst `hburst`, dma_desc `chain`) and
      memmap_tight_32's CDCL cost, as separate items.
