# Plan: emit dvs problems as text (the dv-solve text form)

Design and measurements: `dvs-emit-size.md` (Decision section, grammar draft v1, Locations).
Started 2026-11-28.

## Where the work lives

| What | Where | Branch / base |
|---|---|---|
| dv-solve writer + parser | `build/dvs-text/dv-solve` (git worktree of `packages/dv-solve`) | `dvs-text-form` from `ce5cdd7` (format 7) |
| dv-solve build / install | `build/dvs-text/bld`, `build/dvs-text/prefix` | |
| Round-trip corpus | `build/dvs-text/corpus/images/*.bin` + `.json` (936 format-7 images from 247 tests, captured with the `build/dvs-fix` verilator; `capture.sh`, `extract.py`) | |
| Verilator side | `build/dvs-text/verilator` (git worktree of `packages/verilator`) | `dvs-text-emit` from `6990f2a0b` (`dvs-integ`) |

**Don't touch** `packages/dv-solve`, `build/dvs-fix` or `build/dvs-local`. Another session
(5fefd362) is working there. Commits and pushes are made by the user only.

## Steps

1. **[done 2026-11-28, pushed 2026-11-29 as `51667b1`] dv-solve: text writer and parser.**
   - `dvs_problem_write_text()` takes an image plus metadata: names, a file table, and a
     location and source string per constraint.
   - `dvs_problem_parse_text()` returns the image plus the same metadata, driving the builder.
   - It goes in the libraries Verilator uses: `dv_solve_writer` at verilate time and
     `dv_solve_rt` at runtime.
   - Grammar doc in `docs/`.
   - Tests: a round trip over every node kind and record type, and over the corpus.
2. **[done] dv-solve: measure** (`build/dvs-text/measure-real.md`).
   - Parse time per image across the corpus, and the largest images.
   - Text size against image size.
3. **[done 2026-11-28, pushed 2026-11-29 as `da154a1cc`] Verilator** (notes in `build/dvs-text/step3-notes.md`):
   - Emit the text in place of the image and side arrays.
   - At verilate time: build → print → parse → validate the parsed image → print again must
     equal the first print.
   - Runtime: cache by text address, parse on a miss.
   - Diagnostics read locations and source from the parsed metadata.
3b. **[done 2026-11-28, pushed 2026-11-29 as `3bf63ae10`] Keep `foreach` over fixed-size arrays folded** (notes in `build/dvs-text/step3b-notes.md`).
   - Today a `foreach` over a fixed-size unpacked array or the bits of a vector is unrolled: one
     scalar variable per element, and the body (with its source string) copied per index.
     A `foreach` over a dynamic array or queue is already a dv-solve `(foreach ...)`.
   - Change: make fixed-size arrays dv-solve problem arrays with a fixed size, and keep their
     `foreach` folded. Where the body needs something the folded form can't express (e.g. a
     `dist` with several weights), keep unrolling that loop, so nothing becomes unsupported.
   - Worktree `build/dvs-text/verilator-fold`, branch `dvs-fold-foreach` at 6990f2a0b. The step 3
     patch is applied and staged, so the unstaged diff is step 3b alone.
   - Kept separate from step 3, because `V3SolverDvsBuild.cpp` is the file the other session
     extends on `dvs-integ`. It does not block step 5.
3c. **[done 2026-11-28, pushed 2026-11-29 as dv-solve `328033c`, Verilator `a662628df`] Fold soft `foreach`** (notes in `build/dvs-text/step3c-notes.md`).
   - dv-solve: each instance of a soft constraint in a `(foreach ...)` body gets its own
     priority, in iteration order, so that a folded loop matches the unrolled one.
   - Verilator: drop the "no soft in a folded body" rule from step 3b.
   - Worktrees: `build/dvs-text/dv-solve-soft` (branch `dvs-soft-prio` at ce5cdd7, step 1 patch
     staged; build `bld-soft`, install `prefix-soft`) and `build/dvs-text/verilator-soft`
     (branch `dvs-fold-soft` at 6990f2a0b, steps 3 and 3b staged). The unstaged diffs are step 3c alone.
4. **[done 2026-11-28] Re-measure** with `dvs-emit-size/`, and add C++ compile time.
   - Before: `build/dvs-text/verilator-base` (detached worktree at 6990f2a0b, same dv-solve prefix).
     After: `build/dvs-text/verilator`.
   - `run.sh` (verilate both solvers; `V=` picks the Verilator), `measure.py` (now also counts
     text literals), `compile.sh` (CPU time to compile the model classes, `make <top>__ALL.a`).
   - Work dirs: `build/dvs-text/measure-base`, `build/dvs-text/measure-after`.
5. **Labs:** bump the dv-solve pin, then release notes.

## Round-trip rule

Image bytes need not be identical, because pool order may differ when the parser rebuilds
through the builder. What must hold:
- `print(parse(text)) == text`, and
- the parsed image passes `dvs_problem_validate`.

In Verilator, the image that gets validated is the parsed one, so the runtime builds exactly
what was checked.

## Step 1 result (verified 2026-11-28)

- **Code:** in `build/dvs-text/dv-solve` (uncommitted; also as `build/dvs-text/dvs-text-form.patch`).
  - New `src/c/dvs_text.c`; API in `dvs_writer.h`: `dvs_problem_write_text`,
    `dvs_problem_parse_text`, `dvs_text_meta_free`, `DVS_TEXT_VERSION` 1.
  - Grammar doc: `docs/text_form.md`.
  - `dv_solve_writer` is now merged into one object before its symbols are localized.
- **Tests:**
  - ctest 50/50, which includes the new `test_text` and `test_text_corpus`.
  - All 936 corpus images round-trip, and every parsed image validates.
  - Solving with seeds 1–3 matched on 547 images. Images with arrays or parts were skipped.
  - pytest had the same failures before and after, per the agent: missing scipy/zuspec, and
    formal, perf and doc tests.
- **Sizes:**
  - Text is 25% of the image without metadata and 38% with (placeholder) metadata.
  - Text is about 5% of Verilator's hex source.
- **Time:**
  - Parse: median 1.1 µs, max 42 µs.
  - Print: median 2.0 µs, max 162 µs.
- **Round trip:** bytes are identical in only 4 of 936 images. So step 3 compares the
  reprinted text, never fingerprints.
- **Gaps:**
  - The corpus test makes up its own metadata. Real locations get tested in step 3. The corpus
    `.json` files now hold the real ones; there was a bug in `extract.py`.
  - The printer and parser recurse, capped at a depth of 20000, with no stack guard.
- **Verilator-side wins found** (for step 3):
  - About 37% of image bytes are dead nodes that no record reaches.
  - Unrolled `foreach` keeps constant guards, e.g. `(|| (! (!= 1'd0 1'd0)) ...)`. That is
    why `t_dvs_foreach` is 8× SMT.
  - Fixing both shrinks images and text.
- **Leftover:** a locked agent worktree at
  `packages/dv-solve/.claude/worktrees/agent-a4c4786707d0ba54a` (git-ignored). Remove it with
  `git worktree remove -f -f` once this session ends.

## Status

- 2026-11-28: decision and grammar draft in `dvs-emit-size.md`.
- 2026-11-28: worktree, corpus and plan in place. Steps 1–2 done and verified. Next: step 3, waiting on the other session's `dvs-integ` commit.
- 2026-11-28: the other session committed `dvs-integ` 6990f2a0b. Created worktree `build/dvs-text/verilator` (branch `dvs-text-emit`). Step 3 started: baseline regression first, then emit, check, runtime cache, diagnostics, guard folding.
- 2026-11-28: step 3 done (uncommitted; `build/dvs-text/verilator-text-emit.patch`). 344-test dvs regression unchanged vs baseline (341 pass, same 2 fail). Constraint data -80..-90% on the four sampled tests. dv-solve gained `dvs_handle_var()` (patch updated). Constant foreach guards folded. Next: step 4 re-measure; open: repeated source text in unrolled foreachs.
- 2026-11-28: step 4 done. Results in `dvs-emit-size.md` (section "Re-measured with the text form"): dvs constraint data and calls −87% (7.3 MB → 0.96 MB, SMT 2.4 MB); dvs C++ compile CPU −35% (316 s → 204 s, SMT ~300 s). Next: step 5 (Labs pin bump, release notes); open: per-site source table for unrolled foreach.
- 2026-11-28: step 3b done (`build/dvs-text/step3b-notes.md`). The 344-test list is unchanged from step 3. New tests `t_dvs_foreach_fixed` and `t_dvs_foreach_fixed_unroll` pass. No dv-solve change.
  - Sizes against step 3: text −10.7%, `t_dvs_foreach` 23.2 → 16.3 KB, `t_constraint_array_index_simple` 20.5 → 8.6 KB. Compile time unchanged.
  - Still unrolled: soft constraints in the body, because each index has its own priority; any `dist`; `rand_mode`, randc, element `unique`; structs and handles; arrays across objects (parts).
  - Folding soft foreachs needs dv-solve to give each foreach instance its own priority.
  - Open:
    - dv-solve sometimes fails to solve signed wrapping sums. This is older than step 3b; a dynamic array with the same constraint also fails.
    - V3Width truncates an index to the index width, so `a[i+1]` at the last index reads `a[0]`, not 0. Both forms agree; check this against IEEE 1800 7.4.6.
- 2026-11-28: nothing committed yet, so step 5 waits. Step 3c (fold soft foreach) started in new worktrees `dv-solve-soft` and `verilator-soft`.
- 2026-11-28: step 3c done (`build/dvs-text/step3c-notes.md`).
  - dv-solve: new header flag `DVS_PROBLEM_F_SOFT_ITER` (`dvs_builder_set_soft_iter`, text
    `(flags ... soft-iter)`, image format 7 -> 8). With it, the expansion gives each soft instance
    of a foreach its own priority, in the order of the loops unrolled. ctest 50/50.
  - Verilator: folded bodies may have soft constraints, except over a descending dimension. The
    flag is set when a soft constraint is in any dv-solve foreach. The unrolled `foreach` now goes
    left to right (IEEE 12.7.3).
  - Bugs fixed: dynamic-array (and slot, assoc, nested) foreach soft instances tied on one
    priority, and were ordered soft-major; descending unrolled ranges were ordered in reverse.
  - Regression unchanged vs 3b. Text −1.6% overall: `t_dvs_soft_many` −25%,
    `t_randomize_soft_foreach` −11%.
- 2026-11-29: committed and pushed, each step a commit, linear (user's instruction). Branches are new,
  so the other session's branches were not moved:
  - dv-solve (fvutils/dv-solve): `dvs-text-form` = `51667b1` (step 1); `dvs-soft-prio` = `328033c`
    (step 3c on step 1). Base `ce5cdd7` (on the other session's local `labs-randc-fixes`, which was
    not pushed) is now published as their ancestor.
  - Verilator (mballance/verilator): `dvs-text-emit` = `da154a1cc` (3), `dvs-fold-foreach` =
    `3bf63ae10` (3b), `dvs-fold-soft` = `a662628df` (3c). Base `6990f2a0b` (local `dvs-integ`,
    one ahead of `origin/dvs-integ`) is now published as their ancestor.
  - Not clang-formatted: only clang-format 18 is installed and Verilator wants 21.
  - Step 5 needs these merged into `labs/2026-01` (checked out in `packages/verilator`, the other
    session's) and the dv-solve pin moved to a commit that contains `328033c`.
- 2026-11-29: open items started (see "Open items" below).
- 2026-11-29: open-item fixes committed and merged locally (user's instruction; **not pushed**):
  - dv-solve `main` fast-forwarded 723b4cd -> `46ae420` (signed slices, on `dvs-signed-sum`). That
    also brings `ce5cdd7`'s `labs-randc-fixes` line, step 1 and step 3c onto `main`.
  - Verilator `dvs-integ` fast-forwarded 6990f2a0b -> `d79add32c`, via `dvs-integ-next`
    (worktree `build/dvs-text/verilator-integ`): `dvs-fold-soft` incl. CI's `6e5e7f812`
    format commit, then `ab7a21e11` (descending soft order), `ff3f7bc09` (item.index + SMT),
    `d79add32c` (index full width). One conflict (`item.index` in `V3SolverDvsBuild.cpp`):
    both kept, descending gives `n-1-k`, then `+ lo`. Per-branch commits: `dc9d83202`,
    `7a6662211`, `25d6e87cd` (on `a662628df`).
  - Combined build against `prefix-sum`; 1368-test union list (`integ-list.txt`,
    `integ-regress.log`): 1348 pass, 5 fail = the 3 known dvs-unsupported + 2 ASan OOM. clang-format-21 clean.
  - Next: push (user), then step 5.
- 2026-11-29: pushed (user's instruction): dv-solve `main` at `46ae420`, Verilator `dvs-integ` at
  `d79add32c`. The "not pushed" notes in the open-items table below are now out of date.
- 2026-11-29: randomization test sweep on both solvers (`docs/plan/rand-test-sweep.md`) found 6 SMT
  regressions from `ff3f7bc09`/`d79add32c` (earlier runs used only a dvs-default build). Fixed as
  `f9882ba45` on `smt-regress-fix`, committed (user's instruction), **not pushed**; `dvs-integ-next`
  fast-forwarded to it (local `dvs-integ` in `build/dvs-fix` not moved). SMT 389/0/2, dvs 387 + 4 known.
- 2026-11-29: open items from the sweep in progress, see `rand-test-sweep.md` "Open items".
- 2026-11-29: sweep open items committed on `dvs-integ-next` (user's instruction, not pushed):
  `ba2810536`..`800bd16e2` on top of `f9882ba45`. dvs 395/0, SMT 393/0/2, wide dvs 1351 + 2 ASan OOM.
- 2026-11-29: test restructuring done, staged, uncommitted, on `800bd16e2` (`rand-test-sweep.md`
  "Test restructuring"): 27 behaviour `t_dvs_*` tests renamed, `_dvs`/`_smt` twins that skip when
  redundant. dvs 369/0/43 skip, SMT 401/0/11 skip.

## Open items (2026-11-29)

| Item | Where | State |
|---|---|---|
| Soft order over a descending fixed dimension, incl. `q[2:0][$]` (wrong today, no fallback) | Verilator `build/dvs-text/verilator-desc`, branch `dvs-soft-desc` from `dvs-fold-soft` | done, merged into `dvs-integ` (`ab7a21e11`), not pushed (`verilator-soft-desc.patch`, `open-desc-notes.md`): storage order = foreach order, `ascendingDims` rule dropped; new `t_dvs_foreach_soft_desc`; regression unchanged |
| SMT back-end soft order in `foreach` (check only) | same | done: soft order correct. Unrelated SMT bugs found: softs in a resized dynamic array's foreach ignored on first call; `q[2:0][$]` hard element constraints ignored; out-of-range read not 0 |
| dv-solve fails signed wrapping sums (`q.sum() with (item + item.index) <= 50`) | dv-solve `build/dvs-text/dv-solve-sum`, branch `dvs-signed-sum` from `dvs-soft-prio` | done, merged into dv-solve `main` (`46ae420`), not pushed (`dvs-signed-sum.patch`, `open-sum-notes.md`): bit-slice propagator now passes bounds through signed slices; 36/40 -> 0/2000 failing; new `test_signed_slice`; ctest 51/51 |
| Index truncation (`a[i+1]` at the last index reads `a[0]`) vs IEEE 1800 7.4.6 | `build/dvs-text/verilator-idx`, branch `idx-full-width` from `dvs-fold-soft` (`open-idx-notes.md`) | reported (`open-sum-notes.md`): a general Verilator bug (procedural too), V3Width.cpp:1569 narrows the index. Fixed, merged into `dvs-integ` (`d79add32c`), not pushed (`verilator-idx-full-width.patch`): V3Width keeps index up to 32 bits; SMT reads 0 out of range; follow-ups in V3Unknown/V3SolverDvsBuild/V3Randomize/V3Reloop; 3 new tests; 1361-test run = baseline + new tests; 3 existing tests updated (relied on wrap). Still open: packed bit-select, outer dim of multi-dim, narrow index with non-0 low bound, some SMT paths. |
| `verilog_format` on `t_dvs_foreach_soft.v` | not installed here | skipped |
| dv-solve `item.index` is the offset from the low index, not the SV index, when the low index isn't 0 (older, untested) | `build/dvs-text/verilator-smt`, branch `dvs-smt-fixes` from `dvs-fold-soft` (`open-smt-notes.md`) | done, merged into `dvs-integ` (`ff3f7bc09`), not pushed (`verilator-smt-fixes.patch`): Verilator `reduction()` now adds the low index (dv-solve unchanged); SMT `newSel()` read the wrong element for lo!=0 |
| SMT: softs in a resized dynamic array's foreach ignored on first call; `q[2:0][$]` element constraints ignored | same as above | done, merged (`ff3f7bc09`): resize = foreach array added to the second solve pass; `q[2:0][$]` = dynamic-dim vars re-registered each `randomize()`. 6 new tests; 377-test run 372/3 (only the known 3 fail). Note: procedural `item.index` on a fixed array is always 0 (general bug, upstream too, open) |
| Step 5: Labs pin and release notes | merge `dvs-integ` (33 commits ahead) into `labs/2026-01` (`packages/verilator`, other session); pin dv-solve `46ae420` once pushed | next |
