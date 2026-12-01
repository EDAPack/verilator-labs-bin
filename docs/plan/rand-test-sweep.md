# Randomization test sweep (2026-11-29)

Verilator `dvs-integ` at `d79add32c` (pushed), dv-solve `main` at `46ae420`.

## Method

- List: every `test_regress/t` test whose source uses `randomize`, `rand`/`randc` or
  `constraint` (398 tests, `build/dvs-text/sweep-list.txt`).
- Run twice, same commit, `driver.py -j8`:
  - dvs-default build (`--with-default-solver=dvs`, as Labs ships): `build/dvs-text/verilator-integ`,
    log `build/dvs-text/sweep-dvs.log`.
  - SMT-default build (z3, as upstream): `build/dvs-text/verilator-integ-smt`,
    log `build/dvs-text/sweep-smt.log`.
- Tests that pass `--solver-smt` or `--solver-dvs` themselves use that solver in both runs. All the
  others (about 270, mostly upstream tests) switch solver with the default.

## Results

| Build | Passed | Failed | Skipped |
|---|---|---|---|
| dvs default | 386 | 4 | 0 |
| SMT default | 382 | 6 | 2 (`t_dvs_default*`, need a dvs-default build) |

### dvs-default failures

| Test | Why |
|---|---|
| `t_assoc_array_constraints` | dvs unsupported: random variable of type `class Empty` |
| `t_constraint_assoc_class_member` | dvs unsupported: non-integral member of an object in a dynamic array or queue of class handles |
| `t_constraint_global_arr_nested` | dvs unsupported: random variable of an object in an array of class handles |
| `t_cover_line_expr_cc` | Test issue, not a solver bug. The driver sets `VERILATOR_SOLVER` to a placeholder unless the `.py` calls `have_solver()`, so under SMT `randomize()` fails and the upstream golden records that failure (`if (!randomize())` taken). dvs is a library, does not need the subprocess, and solves. Fix: make the test independent of the solver (e.g. call `have_solver()` and regenerate, or a dvs golden). |

### SMT-default failures: regressions from our own commits (fixed, see below)

All 6 are upstream tests that pass at `6e5e7f812`. They were missed because every earlier
regression used a dvs-default build, where these tests run on dvs.

| Test | Broken by |
|---|---|
| `t_constraint_assoc_arr_basic` (`got=0 exp=9`) | `ff3f7bc09` (item.index / SMT fixes) |
| `t_constraint_cls_arr_member`, `t_constraint_struct_complex`, `t_randomize_copy_constr` (z3: `unknown constant items.00000000.value`) | `d79add32c` (index full width) |
| `t_constraint_dyn_size_class`, `t_randomize_std_array_index` (`$stop`) | `d79add32c` |

Fixed and committed as `f9882ba45` (not pushed) on branch `smt-regress-fix` from `d79add32c` (worktree
`build/dvs-text/verilator-smtfix`, patch `build/dvs-text/verilator-smt-regress-fix.patch`, notes
`build/dvs-text/smt-regress-notes.md`). Only `src/V3SolverSmt.cpp` and `include/verilated_random.h`
change, plus a new test, `t_constraint_elem_member_name`.

- Element names of arrays of structs or handles now match the runtime's names whatever the index
  width. They only matched by luck before: 16 structs or 32 handles already failed at `6e5e7f812`.
- An out-of-range member select reads 0.
- A `std::randomize()` index into a queue counts as solved.
- A `foreach` loop's own element is not bound-checked.
- `write_var` replaces a stale entry after a shallow copy. Queues of structs were already broken
  this way at `6e5e7f812`.

Results with the fix: SMT-default 389 passed, 0 failed, 2 skipped. dvs-default 387 passed, and the
same 4 fail as before (`fixchk-dvs.log`). Still open: no out-of-range check in global
constraints (`m_mid.m_arr[i-1].m_x`), and an out-of-range outer index in a nested member select.

**Process fix:** every Verilator change touching randomization runs this list on both builds.

## dvs-only behaviour tests under SMT

Of the 90 `t_dvs_*` tests:

| Count | Kind |
|---|---|
| 42 | Share their source with an ordinary test, adding `--solver-dvs`. Redundant in a dvs-default build. |
| 28 | Own source, run and check only. These test SV behaviour, not dv-solve. |
| 11 | Check dvs output (text, folding, stats, golden). dvs-specific. |
| 9 | Expect a dvs "unsupported" error. dvs-specific. |

The 28 run under `--solver-smt` (temporary copies, log `build/dvs-text/tsmt.log`, at `d79add32c`,
so some may be affected by the regressions above): **8 pass, 20 fail.**

- Pass: `cmake dist mode null randmode_array soft soft_many unique`.
- SMT rejects or crashes at verilate time (7): `assoc` (C++ compile error), `find_size`,
  `foreach` (unique on multi-dim), `struct` (index to a non-random variable), `with` (complex
  capture), `nested_member` (internal fault), `unpacked_struct` (internal error, `COND`).
- SMT wrong at runtime (13): `array`, `array_compare`, `dist_cond`, `dist_expr`, `dist_rand`,
  `dyn` (`a[i] > a[i-1]` unsatisfied), `enum`, `inline_derived`, `nested_array`, `ops`
  (`t / -3 == 2` unsatisfied), `std`, `struct_member_array` (`s.d.size() == 4` unsatisfied), `wide`.

So dvs is now ahead of SMT on these: SMT fails 20 behaviours that dvs handles. Only 3 known
behaviours are the other way round (the dvs unsupported list above).

## Test restructuring (done, uncommitted, 2026-11-29)

Rerun of the 27 behaviour tests under `--solver-smt` at `800bd16e2` (`build/dvs-text/tsmt2.log`): 8 pass
(`dist mode nested_array null randmode_array soft soft_many unique`), 19 fail. (`t_dvs_cmake`, counted
among the 28 before, checks the CMake manifest flags, so it stays dvs-specific.)

Rules, so that every build runs each behaviour once per solver it can test, and nothing twice:
- Base test (ordinary name, no solver flag): runs on the build's default solver.
- `_dvs` twin: forces `--solver-dvs`; skipped when dvs is the default (the base already runs it).
- `_smt` twin: forces `--solver-smt`; skipped unless dvs is the default.
- A behaviour SMT doesn't support: one test, on dvs (the default, else `--solver-dvs`), skipped without
  dv-solve. No twins.
- The 37 `t_dvs_*` copies of upstream tests (`top_filename` + `--solver-dvs`, no extra checks) act as
  `_dvs` twins: skipped when dvs is the default, unless the base test forces SMT.
- dvs-specific tests (output checks, unsupported diagnostics, CMake) keep `t_dvs_*`.

Renames:

| Old | New | Solvers |
|---|---|---|
| `t_dvs_dist` | `t_constraint_dist_weights` | both (+ `_dvs`, `_smt`) |
| `t_dvs_mode` | `t_constraint_mode_blocks` | both |
| `t_dvs_nested_array` | `t_constraint_nested_dyn_array` | both |
| `t_dvs_null` | `t_randomize_null_check` | both |
| `t_dvs_randmode_array` | `t_randomize_randmode_array` | both |
| `t_dvs_soft` | `t_constraint_soft_priority` | both |
| `t_dvs_soft_many` | `t_constraint_soft_many` | both |
| `t_dvs_unique` | `t_constraint_unique_solve_before` | both |
| `t_dvs_array` | `t_constraint_array_index_var` | dvs |
| `t_dvs_array_compare` | `t_constraint_array_compare` | dvs |
| `t_dvs_assoc` | `t_constraint_assoc_keys` | dvs |
| `t_dvs_dist_cond` | `t_constraint_dist_cond_mode` | dvs |
| `t_dvs_dist_expr` | `t_constraint_dist_expr` | dvs |
| `t_dvs_dist_rand` | `t_constraint_dist_rand_weights` | dvs |
| `t_dvs_dyn` | `t_constraint_dyn_array_queue` | dvs |
| `t_dvs_enum` | `t_randomize_enum_values` | dvs |
| `t_dvs_find_size` | `t_constraint_find_size` | dvs |
| `t_dvs_foreach` | `t_constraint_foreach_arrays` | dvs |
| `t_dvs_inline_derived` | `t_randomize_inline_derived` | dvs |
| `t_dvs_nested_member` | `t_constraint_nested_member` | dvs |
| `t_dvs_ops` | `t_constraint_ops` | dvs |
| `t_dvs_std` | `t_randomize_std_with` | dvs |
| `t_dvs_struct_member_array` | `t_constraint_struct_member_array` | dvs |
| `t_dvs_struct` | `t_constraint_struct_wide` | dvs |
| `t_dvs_unpacked_struct` | `t_constraint_unpacked_struct` | dvs |
| `t_dvs_wide` | `t_constraint_wide_read` | dvs |
| `t_dvs_with` | `t_randomize_with_inline` | dvs |

`t_constraint_oor_nested` also gets an `_smt` twin, and its `_dvs` twin the skip.

Also: `t_dvs_cmake` now builds `t_constraint_soft_priority.v`; the `nodist/dvs_regress` expected file
(`docs/design/dvs_regress_expected.txt`, already stale since `6990f2a0b`) has its 19 entries renamed;
source description lines lose "with --solver-dvs". 3 copies keep running in a dvs-default build because
their base test forces SMT: `t_dvs_foreach_resize`, `t_dvs_queue_array_elem`, `t_dvs_unique_cond`.

Staged, not committed, in `build/dvs-text/verilator-integ` on top of `800bd16e2` (patch
`build/dvs-text/restruct-tests.patch`; also applied to `verilator-integ-smt`). Tests only, no rebuild.
420-file list `build/dvs-text/restruct-list.txt`:

| Build | Passed | Failed | Skipped |
|---|---|---|---|
| dvs default (`restruct-dvs.log`) | 369 | 0 | 43 (34 `t_dvs_*` copies, 9 `_dvs` twins) |
| SMT default (`restruct-smt.log`) | 401 | 0 | 11 (9 `_smt` twins, `t_dvs_default*`) |

The dvs-default build now runs the 9 SMT-capable behaviour tests on SMT as well, and no longer runs
the 43 duplicates.

### Original proposal

- Move the 28 behaviour tests to ordinary names (`t_constraint_*` / `t_randomize_*`) that run on
  the default solver, plus an `_smt` twin for the 8 that pass on SMT. The 20 that fail on SMT get
  an `_smt` twin only once SMT is fixed, or never if SMT is not a target.
- Drop the 42 `--solver-dvs` copies from the Labs regression, or keep them only for the
  SMT-default (upstream) build.
- Keep the 20 dvs-specific tests (output checks and unsupported diagnostics) as `t_dvs_*`.

## Open items (2026-11-29)

| Item | Where | State |
|---|---|---|
| `t_cover_line_expr_cc` depends on the default solver | `build/dvs-text/verilator-integ` (`dvs-integ-next`) | fixed, uncommitted: the `.py` adds `--solver-smt`, which keeps the upstream golden (records `randomize()` failing with no solver). Passes on the dvs-default build. |
| dvs unsupported: the 3 class-handle tests | `build/dvs-text/verilator-cls` (`dvs-class-handle`), patch `dvs-class-handle.patch`, notes `dvs-class-handle-notes.md` | fixed, uncommitted, dvs-only files. Assoc/nested handle arrays as slot arrays; hidden handle slots for key/state-index selects; nested `foreach` flattened over hidden queues; per-object randc history. New `t_constraint_assoc_handle_flat`, `t_constraint_randc_global` (dvs only: SMT has its own gaps there). `HandleArray`/`BadOther` dropped from the `_unsup` tests. |
| SMT: no out-of-range check in global constraints; out-of-range outer index in a nested member select | `build/dvs-text/verilator-smtfix` (`smt-regress-fix`), patch `smt-oor.patch`, notes `smt-oor-notes.md` | fixed, uncommitted. Nested path now gets the `idx < N` check (also guarding `write_var`, an out-of-range C++ read before); nested names use `%0x` (constant vs 32-bit index gave two variables for one element); a non-bit-vector operand passes the condition up instead of `ite` on an array. New `t_constraint_oor_nested` (+ `_dvs` twin). SMT sweep 391/0/2. dvs rejects a non-constant, non-foreach index into another object's handle array (twin skips that part). |
| Test restructuring (above) | `build/dvs-text/verilator-integ`, patch `restruct-tests.patch` | done, staged, uncommitted |
| Step 5: merge `dvs-integ` into `labs/2026-01`, pin dv-solve `46ae420` | `packages/verilator` (other session's) | needs coordination |

### Combined check (2026-11-29)

All three uncommitted changes (cover fix, `smt-oor.patch`, `dvs-class-handle.patch`) applied together on
`f9882ba45` (`build/dvs-text/combo.patch`, 403-test list `combo-list.txt`):

| Build | Passed | Failed | Skipped |
|---|---|---|---|
| dvs default (`verilator-integ`, `combo-sweep-dvs.log`) | 394 | 1 | 0 |
| SMT default (`verilator-integ-smt`, `combo-sweep-smt.log`) | 393 | 0 | 2 |

The dvs failure is `t_constraint_oor_nested` line 77. It only shows when the two changes are combined:
- `y == m_mid.m_arr[k].m_x` with `k` out of range of a handle array gives `got=-64 exp=0`.
- The class-handle change made dvs accept this read. Its hidden handle becomes null, and the
  notes say dv-solve then refuses an unguarded read. Instead, `randomize()` returns 1 with `y`
  unconstrained, which is a bug in any case.
- SMT gave 0. Decided: fail `randomize()` (below).

### Null-handle read (decided 2026-11-29: fail `randomize()`)

Fixed, uncommitted, in `verilator-integ` (combined diff `build/dvs-text/combo2.patch`, notes
`null-read-notes.md`):
- `V3Unknown.cpp`: an out-of-range read of a class handle array gives null, not element 0. This
  affects ordinary code too: a member access through it is now a null-dereference error. This was
  the whole dvs cause, and dvs code is unchanged.
- `V3Randomize.cpp`: a handle comparison (`h != null`) doesn't depend on rand variables.
- `V3SolverSmt.cpp`: a read through a handle array element is checked for range and non-null. An
  unguarded one makes the constraint fail. Only state or handle conditions guard it (IEEE
  18.5.12). In `c ? a[k] : 55`, the range check applies only to its own branch.
- `t_constraint_oor_nested` extended (null element, guards, own array/queue). The `_dvs` twin runs
  the full test.

| Run | Result |
|---|---|
| dvs default, `combo-list.txt` | 395 / 0 |
| SMT default, `combo-list.txt` | 393 / 0 / 2 skip |
| SMT default, 360 more class/array/constraint tests | 359 / 0 / 1 skip |
| dvs default, 1368-test `integ-list.txt` (`null-wide-dvs.log`) | 1351 / 2 / 7 skip. The 2 are the known ASan OOMs under `ulimit -v`; the 3 dvs-unsupported failures are gone |

Still open:
- When `randomize()` fails, rand variables reached through rand handles still change (both solvers).
- SMT drops a soft constraint that reads through a null handle instead of failing the call.
- SMT: a null plain handle on the path (e.g. `m_mid`) is a fatal null dereference; dvs fails the call.
- SMT: `m_mid.m_q[k]` (a queue of handles in another object) doesn't compile.

### Committed (2026-11-29, user's instruction; not pushed)

On `dvs-integ-next` (`build/dvs-text/verilator-integ`), after `f9882ba45`:
`ba2810536` cover test pinned to SMT, `f007f48dc` SMT out-of-range nested paths, `fdbf5851d` dvs
class-handle arrays, `800bd16e2` null-handle reads fail `randomize()`. The tip is the tested tree
(the sweeps above). The intermediate commits were not built on their own.
Next: test restructuring; step 5 (needs the other session's `packages/verilator`).
