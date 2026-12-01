# Release run: Verilator Labs 2026.02 (dv-solve default, Z3 bundled)

Executing the owner runbook in `docs/launch/README.md`. Owner authorized all commits, pushes and
tags on 2026-12-01, including dv-solve `v0.6.0` (PyPI) and the labs release tag.

## Steps

1. Verilator `mballance/verilator` `dvs-integ`: in `build/dvs-text/verilator-integ`
   (`dvs-integ-next`), commit the staged test restructuring, `verilator-alpha-scope.patch`,
   `verilator-order-msg.patch`; rebase on `origin/dvs-integ` (gained a bot `Apply 'make format'`
   commit, docs only, so no longer a fast-forward); push to `dvs-integ`.
2. dv-solve `fvutils/dv-solve`: commit `alpha-release` (docs, version 0.6.0) and
   `dvs-order-limit`; merge into `main`; push; tag and push `v0.6.0` (wheels to PyPI).
3. Recipe `edapack/verilator-labs-bin`: commit the recipe changes (Z3 bundle, dvs default,
   smoke test, examples, launch docs, issue forms), push `main`, create issue labels. Check a
   dev CI build.
4. `labs/2026-02` via `skills/labs-integrate`; push labs branch + source tag, then the release tag
   (starts the release build).
5. Check the published release (runbook step 5).

## Status

- 2026-12-01: started. Patches checked: all apply cleanly.
- Step 1 done: `mballance/verilator` `dvs-integ` at `6eb6316f8` (3 commits on top of the 5 in
  `dvs-integ-next`, rebased on the bot format commit `a140e42c6`). Tree checked identical to
  the tested launch tree (`build/dvs-text/verilator-launch`).
- Step 2 done: `fvutils/dv-solve` `main` at `4464c92` (`18c1ebc` release 0.6.0 + docs,
  `4464c92` ordering-chain fix), identical to `build/dvs-text/dv-solve-launch`; tag `v0.6.0`
  pushed (wheels workflow running).
- Step 3 done: recipe commits `26dd64e` (recipe), `c5bfa50` (examples), `e7ad4f5` (docs) pushed
  to `origin` (Forgejo), mirrored to GitHub. Labels `dvs`, `solve-failure`, `performance`,
  `build` created. Not committed: `blog_post_1.md`, `roadmap.md`, `docs/blog/` (owner's drafts).
  CI here is dispatch-only, so the first CI build of the new recipe is the release itself;
  a failure there means a re-spin (`labs.py release-tag --respin N`).
- Step 4 in progress, clone `build/labs/verilator` (separate from `packages/verilator`).
  Upstream master `b90547e6d` has `2958904e9` (2026-11-23, "Clean up array select handling"),
  which removes `VCMethod::ARRAY_AT`; dvs-integ uses it in 31 places. So `labs/2026-02` is cut
  from `74e46235e`, the upstream commit just before it (151 of the 218 new upstream commits).
  **Follow-up for 2026-03: port dvs-integ to AstDynArraySel/AstQueueSel.**
  Merge conflicts resolved (V3AstAttr.h, V3Randomize.cpp, V3SolverSmt.cpp x2; t_debug_emitv.out
  golden to regenerate), merge commit `af8336cf6`. No glue commits.
  Quick gate, first try: build failed: upstream `AstStructSel` now takes the `AstMemberDType*`,
  not the member name (3 sites in `V3SolverDvsBuild.cpp`). Ported in the merge commit (it can't
  go on dvs-integ, whose base has the old constructor), with the regenerated
  `t_debug_emitv.out` (`rarray[i]`, dvs-integ's full-width index). Merge commit now `59a8dcac0`.
  Quick gate PASS (40 passed, 41 skipped `_dvs` twins/vltmt, 0 failed) once run with an
  absolute `--verilator` path (a relative one made driver.py probe another Verilator install)
  and with only `z3` on PATH (`build/z3-recipe/inst-full/bin` also holds a Verilator).
  `labs.py`: `test -j N` now also caps driver.py (it was hard-coded `-j 0` = all cores);
  uncommitted, to go in with the release record. Full gate (`test -j 8`) started.
- Full gate 1 (`59a8dcac0`): 7749 passed, 68 failed. Triage against plain upstream `74e46235e`
  (`build/labs/upstream-base`, same failing tests): 55 fail there too. They're sanitizer tests (ASan/TSan
  can't reserve address space under `ulimit -v`), plus `t_dist_lint_py` (no pylint/ruff on host)
  and `t_dist_untracked` (`.mypy_cache` from it). Labs-only: 4 new upstream randomization tests
  (dv-solve unsupported; one aborted with map::at) and 5 dist checks on dvs code.
- Fixes: on `dvs-integ` (pushed, now `779e0e395`): `ae61fcb49` static rand member through a handle
  reported unsupported (was the abort); `779e0e395` dist checks (member comments, getset order,
  VL_SNPRINTF, VL_NOT_FINAL, option summary, randomize_result in 5 tests). Labs branch rebuilt:
  merge `33be4e422` (rerere + AstStructSel port + emitv golden), glue `da6016e56` pins the 4
  tests to `--solver-smt`. Full gate 2 running. Plan: rerun the sanitizer failures without
  `ulimit -v`, then `record --waive` with that evidence.
- Full gate 2 (`da6016e56`): 7762 passed, 55 failed, every one also failing on plain upstream
  (53 ASan/TSan under `ulimit -v`: 54/54 pass rerun without it; `t_dist_lint_py`,
  `t_dist_untracked`). Recorded with `--waive` (`releases/v5.055-labs.2026.02.yaml`).
- Step 4 done: source tag `v5.055-labs.2026.02` at `da6016e56`; pushed `labs/2026-02` and the tag
  to `mballance/verilator`; recipe `d35e412` (labs.py -j), `56a40db` (this file), `0a52773`
  (record) and release tag `v5.055-labs.2026.02` pushed to origin. GitHub: Release tag run
  `46596470492` passed and dispatched CI run `46596489886`.
- dv-solve `v0.6.0` wheels: `macos-arm64` job was cancelled at start, so PyPI publish was
  skipped; failed job rerun (run `46581414771`).
- Step 5 done: CI run `46596489886` green on all 7 platforms; release published:
  https://github.com/EDAPack/verilator-labs-bin/releases/tag/v5.055-labs.2026.02 (binaries,
  `verilator-labs-examples-…`, `verilator-labs-src-…`). From the downloaded
  manylinux_2_28_x86_64 tarball (checksum OK): `try-it.md` commands as written (`Solver back-end =
  dvs`, bundled `z3` 4.15.4 first), examples copied from `share/verilator/examples/dvs/`,
  `make compare SEEDS=2`: 0 unsat / 0 bad on both back-ends, dvs 4.4x-55000x faster.
  `announcement.md` filled in with the version; posting is the owner's.
- Open:
  - dv-solve 0.6.0 is not on PyPI: GitHub retired `macos-14`, so the `macos-arm64` wheel job is
    cancelled and publish skipped. Workflows moved to `macos-15` on main (`d03dc5b`). Owner:
    tag `v0.6.1` (bump BASE) or move `v0.6.0`.
  - 2026-03: port dvs-integ to upstream `2958904e9` (AstDynArraySel/AstQueueSel) so labs can
    take upstream master again; drop the SMT pins as dv-solve supports those constructs.
