# Plan: labs release 2026-02

Status file for the second Verilator Labs release. A fresh session can pick
up from here. The release procedure itself is `skills/labs-integrate/SKILL.md`.

## Goals (from the owner, 2026-11-27)

1. Bring in the latest `dvs-integ` (topic `dvs`).
2. Bring in the latest dv-solve.
3. Z3 is the bundled SMT solver and replaces bitwuzla.
4. dv-solve (`--solver-dvs`) is the default constraint back-end where it is
   shipped.
5. Publish a Verilator source `.tar.gz` (the merged labs tree) with the
   binaries.

## Where things stand (2026-11-27)

- Previous release: `v5.055-labs.2026.01` (published as `.3`). Base upstream
  `d3b4783d2`. upstream/master is now 169 commits ahead.
- `dvs-integ` tip is `6c9655bf3`, with 6 commits since 2026.01: riscv-dv
  constraints, std::randomize enum fix, one-operand SMT-LIB ops, updated
  expected results. It is 170 commits behind upstream/master.
- `origin/labs/2026-01` is at `dc2fbd3`, but the source tag is at `7ce82b5`, so
  the branch moved after tagging. This is harmless (releases build from the
  tag), but `glue` takes `labs:` commits from the previous *release*, so check
  what dc2fbd3 adds before cutting.
- dv-solve: no new tag. `v0.5.0` does not contain the embeddable libraries.
  `main` is at `723b4cdf1`, 17 commits past the old pin `52262e3`.

## Steps

| Step | Status | Notes |
|---|---|---|
| 1. Re-pin dv-solve to main `723b4cdf1` | done (uncommitted) | `build-inputs.yaml`; `labs.py validate` ok |
| 2. Z3 replaces bitwuzla in the recipe | done, uncommitted: built from source per target, 4.15.4 | `z3-bundle.md` |
| 3. dv-solve as the default back-end (topic change on `dvs-integ`) | option done, committed locally, not pushed | `dvs-integ` 2b88ffaa1 in the `build/dvs-fix` worktree; open decision below |
| 3a. DVS passes every non-SMT-specific upstream randomization test (owner's priority, 2026-11-27) | in progress | triage `docs/plan/dvs-default-triage.md`; status below |
| 3b. Source tarball asset | done, uncommitted: `verilator-labs-src-<ver>.tar.gz` with Verilator + dv-solve + CaDiCaL + BUILD.md (owner wants it in the launch, 2026-11-30) | `scripts/build.sh` `make_source_tarball` |
| 4. Smoke test covers both back-ends | todo | below |
| 5. Integrate `labs/2026-02` (`labs-integrate` skill: cut, merge, glue, test, record, tag) | todo | after 3 is pushed |
| 6. Release-tag and push (owner) | todo | |

### 2. Z3 replaces bitwuzla

**Updated 2026-11-29:** investigated in `docs/plan/z3-bundle.md`. The owner
decided to build Z3 from source for each target. It is pinned to
`tag:z3-4.15.4`, the newest version that builds on manylinux2014. About
1.5-2 days of work. The sketch below is superseded where it differs; the
report lists the corrections.

- `build-inputs.yaml`: replace `bitwuzla` with `z3`
  (`https://github.com/Z3Prover/z3`, `latest-release`, currently `z3-5.3.3`,
  2026-10-29). Update the header comment.
- Build Z3 from source. Its prebuilt Linux binaries need glibc >= 2.31, and
  the Linux builds run on manylinux2014 (glibc 2.17). Use CMake with
  `-DZ3_BUILD_LIBZ3_SHARED=OFF -DZ3_BUILD_EXECUTABLE=ON` and no Python or Java
  bindings, then install only `bin/z3` (plus `LICENSE.txt` under
  `share/licenses`). Expect roughly 15-25 minutes per platform.
- `CMakeLists.txt`: replace the `WITH_BITWUZLA` block (python-venv, gmp, mpfr,
  bitwuzla ExternalProjects) with a `WITH_Z3` ExternalProject. Verilator gets
  `--with-solver=z3 --in`, so `CFG_WITH_SOLVER` is `"z3 --in"`. Watch the
  quoting through `VERILATOR_SOLVER_ARG`, because the value contains a space.
  The Cygwin branch of the Verilator ExternalProject (around
  `CMakeLists.txt:297`) hard-codes `--with-solver=bitwuzla`; change it too.
- `scripts/build.sh`: change `-DBITWUZLA_TAG` to `-DZ3_TAG`. Remove the gmp
  and mpfr DLL copy for Cygwin. Update `scripts/build-local.sh` and the
  `ci.yml` override example.
- `bin/z3` must be found at run time. Verilator runs the solver through
  `$PATH`, and so did bitwuzla, so behaviour stays the same. Confirm the smoke
  test runs with only `<root>/bin` on PATH and no system z3.
- Windows (MinGW): today it ships with no bundled solver. Proposal: keep it
  that way and still configure `--with-solver=z3 --in`, so a z3 on PATH
  works. Open question for the owner.

### 3. dv-solve as the default back-end

Done as configure `--with-default-solver=smt|dvs` on `dvs-integ`
(2b88ffaa1, local commit in the clone's worktree `build/dvs-fix`, not pushed):

- The default is `smt`, so upstream behaviour does not change. `dvs` needs
  `--with-dv-solve`, and configure errors without it.
- `VSolverBackend()` defaults to DVS under `VL_DEFAULT_SOLVER_DVS`.
- `verilator -V` shows `Solver back-end = dvs|smt`, and
  `--get-supported DV_SOLVE_DEFAULT` returns 1 for a dvs default. The test
  driver has `have_dv_solve_default`.
- With dvs only as the default, the `Unsupported: ... with --solver-dvs`
  errors add `(the default back-end; use --solver-smt)` (`dvsUnsupportedWith()`).
- Tests `t_dvs_default` and `t_dvs_default_unsup` skip unless the build is
  dvs-default. Docs are in `exe_verilator.rst`.
- Checked by building against dv-solve main 723b4cd (`build/dvs-main/prefix`).
  `dvs-integ` needs this dv-solve (`dvs_dist_entry_ex_t`), so the old pin
  52262e3 no longer builds it.

**Open decision: DVS has no fallback** (`V3SolverDvsCheck.cpp`, design D2).
With dvs as the default, 95 of 282 upstream randomization tests
(`t_constraint*`, `t_randomize*`, `t_rand*`, `t_std_randomize*`) fail,
mostly with Unsupported errors on common constructs: `dist` under a
condition, `$countones`/`$onehot`, functions in constraints, struct members,
rand vars wider than 64 bits, `**`, `unique` in a condition, and assoc
arrays. Log: `build/dvs-default-t4.log`. User testbenches that use these
would fail to compile until `--solver-smt` is added. The options:
(a) ship dvs as the default anyway; (b) per-site fallback to SMT for
unsupported constructs (a topic change, and it reverses D2); (c) keep smt
as the default for now.

Recipe and gate, once decided:

- `build.sh` passes `--with-default-solver=dvs` only when dv-solve built.
- The gate's upstream suite has to keep testing SMT on a dvs-default build.
  Either the gate builds with the smt default, or the driver adds
  `--solver-smt` to tests that name no back-end.

### 3a. DVS coverage of upstream tests (status)

All the work is on `dvs-integ` in the worktree `build/dvs-fix`. Commits are
local only, not pushed. To build: `make -j` there, already configured with
`--with-dv-solve=build/dvs-main/prefix --with-default-solver=dvs`. To
re-run the set:
`cd test_regress && python3 ./driver.py -j N $(cat ../../dvs-default-set.txt)`.

Starting point: 95 of 282 fail (`build/dvs-default-t4.log`).

- [x] 28 SMT-specific tests now pass `--solver-smt` (8c07cf3be).
- [x] Internal fault on a cycle of rand class handles (372954633,
      `t_dvs_prepost_nested`).
- [x] `+verilator+wno+unsatconstr` was ignored by DVS (4d83ad27f,
      `t_dvs_unsat_nowarn`).
- [ ] Batches run one at a time; they share the same files:
      A = GAP-1..3 done (627965c68, dc601eda0, 731cd3d06; the set now has
      59 failures; t_constraint_countones needs dv-solve: a 33-bit
      `$countones==1` always gives the same value, dvs_bbsolver.c:1229.
      Workarounds measured: `$onehot`/countones==1 as `x == 1 << s`
      (s < W) varies on the default engine; any k needs a dv-solve fix.
      Log: scratchpad dvs-pop/variants32.log);
      B = GAP-4..7 done (430d19a2d, 949eb939f, fafd81741, ed0199a46; set
      now 53 failures; unique_cond/json_only made --solver-smt; still out:
      t_constraint_implication_set = dv-solve "could not solve" on a
      conditional `!=` of array elements, needs dv-solve);
      C = GAP-8, 9 done. GAP-9 cb8ad3f53 (structs; still out:
      t_constraint_struct_unref, t_constraint_foreach = nested dyn arrays in
      dyn-array struct elements; struct_complex, copy_constr = GAP-12).
      GAP-8 (`dvs-gap8-randc` 06d0bcbbf) MERGED into dvs-integ but the
      merge committed and pushed as 3a6af26ca (origin/dvs-integ). Worktree now configured against
      `build/dvs-local/prefix` (dv-solve `labs-randc-fixes`).
      Set result after merge + F fixes: 39 failures
      (`build/merge-fails2.txt`, log `build/merge-full2.log`), no regressions;
      D = GAP-10, 11 (in progress): GAP-10a/b/c DONE, uncommitted in
      dvs-fix (selector variable per dist + solve stage; set now 34
      failures, `build/gap10-fails.txt` minus t_constraint_dynarray_randmode;
      dist_randmode_dynamic_array/_frozen wait on GAP-13. Known silent bug:
      `dvsRandVarUnsupported()` returns early for dyn arrays of structs, so
      rand_mode()/randc on them is ignored, not reported; fix with GAP-13).
      dv-solve part DONE, uncommitted on labs-randc-fixes, installed to
      build/dvs-local/prefix-next: DVS_REF_WORDS (wide scalars and array
      elems; wide problems go to bit-blast; wide + soft/dist/randc refused),
      dist guard/entries may read rand vars (implicit earlier stage). Unit
      suite = baseline (pytest-g-full.log), ctest 48/48. Known weakness:
      bit-blast sampler skews value distribution under range constraints.
      Verilator side of GAP-11/10d DONE, uncommitted in dvs-fix (built
      against prefix-next): set 24 failures (`build/d2-after-fails.txt`),
      no regressions. Wide vars native only in sites without soft/dist/randc
      and not parts; else 32-bit word vars, whole reads reported. Trap:
      after changing --with-dv-solve, delete src/obj_*/V3Options.o (holds
      DV_SOLVE_ROOT). Still out: t_constraint_assoc_arr_wide (GAP-12).
      Follow-up running: dv-solve bugs where validate accepts but randomize
      errors (wide expr + soft on CDCL; arrays + any >64-bit op), repros
      build/d2-repros/: FIXED in dv-solve (uncommitted; new dvs_narrow.c
      narrowing pass + bit-blast fallback; validate refuses exactly the
      un-narrowable shapes, UNSUPPORTED_WIDTH). Unit 1529 pass/5 fail
      (baseline set), ctest 48/48. Verilator follow-up DONE (uncommitted):
      both refusals lifted (whole wide reads = EXPR_CONCAT of word vars,
      validate reports the rest); signed `>>` already cast, test added.
      Set still 24 (`build/d3-after-fails.txt`), none wide-related.
      BATCH D DONE, committed and pushed 2026-11-28: dvs-integ cf14d024b
      (origin, rebased on CI's 'make format' eea3e0f37); dv-solve
      fvutils/dv-solve branch `labs-randc-fixes` c4f59f2 (not main).
      build-inputs.yaml still pins dv-solve 723b4cd: re-pin to the branch
      (or its merge into main) before the labs build.
      BATCH E (uncommitted in dvs-fix, on cf14d024b; status per gap):
        - GAP-16 DONE: `==`/`!=` of whole fixed unpacked arrays (random
          index = values() ITE choice; state side = stateValues), Build
          arrayEqual(), Check checkArrayCompare(); test t_dvs_array_compare;
          t_randomize_std_array_index passes. Still refused: arrays of
          unpacked structs/non-integral elems.
        - GAP-12 DONE: string/wide keys = ordinals (runtime VlDvsKey,
          vlDvsOrdinal); assoc of assoc/unpacked/struct = problem array of
          leaves per rand member + ordinal array (VlDvsLeaves/VlDvsOrdinals,
          Build assocElem(), Check checkAssocPath()); assoc size() = state;
          byte-key signedness bug fixed. Test t_dvs_assoc. Pass now:
          assoc_arr_basic, assoc_arr_wide, solve_before_assoc, assoc_size,
          copy_constr. Refused: ordinal key read as a value or used at another
          array's foreach; nested elements as a whole; struct_complex (dyn
          arrays inside structs, not GAP-12).
        - GAP-13 DONE: hold of static vars via DvsSite::staticRandModeVarp;
          dyn/queue/assoc hold = per-element `on || a[i]==copy[i]` against a
          STATE copy (stateArrayId) + size hold if sized; dyn-of-struct
          early-return bug fixed (fieldsUnsupported, randc/mode now checked).
          Test t_dvs_randmode_array. Pass now: rand_mode_static,
          scoped_arg_array_randmode, dist_randmode_dynamic_array. Note: the
          front end's randomize(args) only clears the mode arrays of the
          args (static array untouched), same for SMT.
        - GAP-14 DONE (Verilator only, no dv-solve change): an inline site
          on a class extended with constraints, when neither it nor any
          derived class has slots, is no longer a site part: a virtual
          method `__Vdvs_<randwith>` per class (C and each derived), each a
          full site (its classSite + a clone of the inline items, args
          cloned and remapped), called from the with-function
          (V3SolverDvs newVirtualSiteResultp/hasVirtualSite). Test
          t_dvs_inline_derived. Pass now: with_size, dynarray_struct.
          Still a site part (dyn arrays refused) with rand class handles.
          t_dvs_unsup goldens regenerated.
        - BATCH E DONE, uncommitted in dvs-fix (no dv-solve change): set 13
          failures (`build/e-after-fails.txt`, was 24), no regressions;
          clang-format-21 applied to changed lines. Remaining 13 are
          GAP-15/17/18/19 plus struct_complex/struct_unref (dyn arrays and
          structs inside structs), enum_lambda_arg (find), dyn_size_class,
          dist_randmode_frozen (random index into a handle array).
        - Owner decisions 2026-11-28: keep the GAP-14 virtual-method path
          for all extended classes without rand handles (no limiting).
          Dyn arrays in inline/cross-object parts with rand class handles
          need a dv-solve design: `docs/plan/dvs-shared-arrays-design.md`.
        - BATCH E committed and pushed 2026-11-28: dvs-integ 8b9bdd736.
          Shared-arrays design (option A) agreed with owner, incl. the
          suggested answers to its open questions (§5 there). Not started.
        - BATCH F started 2026-11-28. Order: GAP-15 (bitset for the
          active-soft mask; dv-solve + Verilator) first, implemented now.
          GAP-17/18 get a design note first (`docs/plan/dvs-nested-arrays-design.md`),
          read-only investigation in parallel. GAP-19: the parts covered by
          the shared-arrays design go there; the remainder is its own packet.
        - GAP-15 DONE, uncommitted (dv-solve labs-randc-fixes + dvs-fix):
          active-soft mask is a word array (`DVS_HAS_MANY_SOFTS`); test
          t_dvs_soft_many, dv-solve tests/unit/test_soft_many.py. Set 11
          failures (`build/f15-after-fails.txt`, was 13), no regressions;
          dv-solve unit no new failures (`build/dvs-local/pytest-f15.log`;
          run pytest on `tests/unit` explicitly). Known, pre-existing: a 2nd
          checkpoint/pin/solve after softs were dropped returns UNSAT.
        - GAP-17/18 design written: `docs/plan/dvs-nested-arrays-design.md`
          (GAP-17 flatten in Verilator ~5d; GAP-18 solve-before edges as
          problem data in dv-solve ~5-6d). GAP-17 decisions (§8 there):
          inner sizes as state + warning like SMT; option C deferred.
          GAP-17 DONE, uncommitted in dvs-fix (Verilator only): set 8
          failures (`build/f17-after-fails.txt`, was 11), no regressions.
          New tests t_dvs_nested_array{,_size,_unsup}. Deviations: no row-start
          array (reads are O(all leaves)); a 1-bit RAND outer-size array when
          q.size() is constrained. Status in the design doc. foreach class F
          (dyn-array member of struct elements) not covered.
          GAP-18 decisions recorded (design §8: 16-bit stages, B only, SMT
          behaviour for F, call-time cycles).
        - GAP-18 DONE, uncommitted (dv-solve + dvs-fix): `dvs_builder_add_before`,
          `DVS_HAS_SOLVE_BEFORE`, `DVS_RANDOMIZE_ORDER_CYCLE`, 16-bit order,
          image format 6 -> 7 (shared-arrays imports must ride the same bump).
          Parts via array_base (one more use for shared-arrays step 1). Test
          t_dvs_solve_before_elem. Set 8 failures (`build/f18-after-fails.txt`,
          unchanged), pytest no new failures (`build/dvs-local/pytest-f18.log`).
          t_constraint_foreach E/G/H pass; still fails on class F (dyn array
          under a struct member, `cfg[i].subcfg[j].d`): needs GAP-17 nested
          groups through a member path. Not started.
        - Batch F next steps, agreed 2026-11-28 (run in this order, one
          heavy job at a time): (1) nested groups through struct member
          paths -> foreach class F, maybe struct_complex/unref; (2)
          `find(...).size()` as a counting reduction -> enum_lambda_arg;
          (3) shared-arrays step 1 (`dvs-shared-arrays-design.md`), on the
          same image format 7 bump.
          Step 1 DONE, uncommitted (dvs-fix only): set 6 failures
          (`build/f19s-after-fails.txt`), foreach + struct_unref pass, no
          regressions; test t_dvs_nested_member; design doc §10. Path through
          a rand intermediate member refused. struct_complex is a different
          cause (dyn arrays as members of a scalar rand struct, no outer dim).
          Step 2 DONE, uncommitted (dvs-fix only): set 5 failures
          (`build/f19f-after-fails.txt`), enum_lambda_arg passes, no
          regressions; tests t_dvs_find_size{,_unsup}; note in
          dvs-default-triage.md. Also fixed: silent mis-solve of reductions
          over non-rand arrays whose `with` reads a rand var (now unrolled
          or refused); V3Dead dangling find_index queue type (V3AstNodes.cpp,
          upstream latent). Front-end bug seen, not investigated: inline
          `randomize() with { vals.find(x) with (...) ... }` on a non-rand
          array -> "Member call on object LAMBDAARGREF __Vrandwith_obj".
          Step 3 DONE = shared-arrays staging steps 1-2, uncommitted
          (dv-solve only): array_base -> array_map; array exports/imports
          (`DVS_HAS_ARRAY_IMPORTS`, `dvs_builder_add_array_export/_import`,
          `dvs_handle_array_import`) in format 7, header 128 -> 136 bytes,
          ArraySpec 32 bytes. ctest 48/48, pytest = baseline
          (`build/dvs-local/pytest-sa2.log`), DVS set 5 failures unchanged
          (`build/sa-after-fails.txt`). Details/deviations: shared-arrays
          design §8. Next: staging 3 (capture test 11, builder_api.md, tag +
          ivpm bump) and 4-5 (Verilator layout/exports/imports, site parts).
          Not started. Plan for all 5 remaining failures (order, items,
          estimates): `docs/plan/dvs-remaining-five-plan.md`.
          R7 (Track 2) done, uncommitted (2026-11-28): dist_randmode_frozen
          passes; DVS set 4 failures (`build/r7-after-fails.txt`), no
          regressions. Also fixed __VBasicRand ignoring rand_mode on arrays of
          handles (V3Randomize.cpp). Track 3 (SM) done 2026-11-28, uncommitted: struct_complex passes, set at 3 failures (build/sm-after-fails.txt). Track 1 (SA3-SA5) done 2026-11-28, uncommitted: dyn_size_class passes, set at 2 failures (build/sa-after-fails.txt); dv-solve tag/ivpm bump is the owner gate. Committed: dvs-integ 6990f2a0b, dv-solve labs-randc-fixes ce5cdd7 (not pushed). Next: the owner's change to the constraint-set representation in the compiled binary, then Track 4 (GAP-19) in this packet.
      Still refused: dist/unique of wide vars, dyn arrays of wide elems in
      soft/dist/randc sites, wide reads in cross-object parts; E = GAP-12..14, 16;
      F = dv-solve library fixes, made in `packages/dv-solve` (the owner's
      call, 2026-11-27; clone of fvutils/dv-solve at 723b4cd, with
      `packages/cadical` rel-3.0.1; both in ivpm.yaml default-dev). Local
      commits only; the owner pushes, then build-inputs.yaml is re-pinned.
      F covers:
        - GAP-15: more than 64 soft constraints.
        - GAP-17: nested dynamic arrays and multi-dim foreach.
        - GAP-18: per-element solve order.
        - GAP-19: some arrays of class handles.
        - `$countones == k` gives the same value every time
          (dvs_bbsolver.c:1229).
        - "could not solve" on a conditional `!=` of array elements
          (t_constraint_implication_set).
        - "could not solve" on a 32-bit multiply after solve-before
          (t_constraint_solve_before_array).
      Build it into `build/dvs-local/prefix`, and point the worktree's
      configure at that prefix after batch C.
      F also covers the two randc bugs above (GAP-8).
      F status: randc bugs FIXED, `packages/dv-solve` branch
      `labs-randc-fixes` 002d131 (one root cause: a variable whose range is
      all randc holes was returned as a model, so the cycle never ended;
      fix `_hole_dead()` in dvs_search.c; tests tests/unit/test_randc_cycles.py).
      Installed into `build/dvs-local/prefix`. Full unit run after: no new
      failures (`build/dvs-local/pytest-after.log`). Next: after GAP-9, point
      dvs-fix at build/dvs-local/prefix, merge `dvs-gap8-randc`, re-run.
      Also FIXED on `labs-randc-fixes`: countones==k sampling cd93c1f,
      implication_set (nested slice mod) 7f6db76, wrapping multiply after
      solve-before 949aa20 (reverse order `solve ticks before prescale`
      still times out; not in upstream tests). Unit suite: no new failures
      (one load-related timing flake). Remaining F: GAP-15, 17, 18, 19. Baseline unit run before any change
      (`build/dvs-local/pytest-before.log`, venv `build/dvs-local/venv`):
      8 failed, 1147 passed, 2 collection errors.
- [ ] **Resource limits (2026-11-27, after the session overloaded the
      machine with memory):** one heavy job at a time, at most two agents.
      Verilator `make -j8`, `driver.py -j8`; dv-solve pytest `-n 4` with
      `--deselect tests/unit/test_thrash_memory.py`; wrap test runs in
      `ulimit -v 16000000`. Cause: dv-solve pytest `-n 16` (including
      test_thrash_memory) at the same time as a Verilator build and regression.
- [ ] GAP-1..19, cheapest first (see the triage). Each fix gets a
      `t_dvs_*` wrapper test that passes `--solver-dvs`, so smt-default
      builds cover it too.
- [x] The unsat core report tests are SMT-only for now (fbf162c09): the
      owner's call, since dv-solve has its own diagnostics, which
      dvs-integ uses. The solve_before_array issue is in batch F.

### 3b. Source tarball asset

edapack-common@v1 `build-release.yml` publishes every `*.tar.gz` and
`*.sha256` that a build leg writes to `$OUT_DIR` (`:656-667`, `:728-732`),
so this needs a change in this repo only. In `scripts/build.sh`, after
`ec_make_tarball`, on `manylinux_2_28_x86_64` only:

1. `git archive "$vlt_sha"` into `verilator-<EC_VERSION>/`.
2. Run `autoconf` there (`configure` is not tracked) and remove
   `autom4te.cache`.
3. Run `ec_make_tarball` to make `verilator-src-<EC_VERSION>.tar.gz` and its
   `.sha256`.

The release notes should tell users to build it with
`VERILATOR_SRC_VERSION=<tag>`, because an archive has no `.git` for
`src/config_rev`.

### dvs on Windows and macOS (assessment, 2026-11-27)

**Windows (MinGW).** dv-solve does not compile there: kissat
`bitfield.h:23` guards on `_MSC_VER` only, and CaDiCaL uses
`getc_unlocked`. Both are 1-line fixes, confirmed in a local MinGW cross
build. The real blocker is the static runtime. The ELF path (`ld -r` +
`objcopy`, `cmake/dvs_localize.cmake:31`) mistakes PE COMDATs for
definitions to localize, so `libdv_solve.a` links with 1217 undefined
references, while build.sh's existence check passes. Changes needed:
- dv-solve: a MinGW branch that archives the objects with the MSVC CaDiCaL
  rename header, install the `.pc` files only with a runtime, and a MinGW CI
  job. About 1-2 days.
- `dvs-integ`: `dv_solve.m4:61` uses `pwd`, which bakes an MSYS path; the
  fallback in `V3Options.cpp:69` uses `-ldl`. About half a day.
- `build.sh`: put dv-solve in `$release_root/dv-solve`, and replace the file
  check with a link test. 1-2 hours.

**macOS.** Smaller. ld64 `-r -exported_symbol` already works for CaDiCaL
(`cadical.cmake:138-168`), so use the same recipe for `dv_solve_rt.o`, plus
the `.pc` fix. About a day plus a CI round, not verified locally.

### CI issues from 2026.01

These were fixed: the dep-set name (3adf9c4), macos-14 retired (6597162),
and macOS `.pc` without a runtime (b97fe53, worked around).

Still open:
- dv-solve fails on Windows every run; it is tolerated (above).
- The `--solver-dvs` smoke test is skipped on macOS and Windows.
- The bitwuzla meson build warns `ninja: Could not initialize jobserver`
  (harmless, and goes away with Z3).
- Node 20 deprecation warnings come from the actions pinned in
  edapack-common; bump them there.

### 4. Smoke test

- `tests/run_smoke_test.sh`: with the defaults (no `--solver-*`), check that
  dv-solve ran on Linux (`dvs_solver.log` has solves) and that Z3 ran
  elsewhere. Add an explicit `--solver-smt` run that checks the bundled
  `bin/z3` ran.

## Next action

The owner decides the DVS default (above) and Windows. Then push
`dvs-integ`, and do steps 2, 3b and 4 in the recipe.
