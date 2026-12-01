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
