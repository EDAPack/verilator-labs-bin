# dv-solve alpha launch kit (Verilator Labs 2026.02)

A soft launch: dv-solve on by default in the Linux Labs build, and an open
call for feedback on serialization blow-ups, unexpected solve failures and
slow solves. Plan and status: `docs/plan/alpha-launch-plan.md`.

## Contents

| File | For | What |
|---|---|---|
| [announcement.md](announcement.md) | users | The soft-launch post. Fill in `<version>`. |
| [try-it.md](try-it.md) | users | Install, what changes vs SMT, run-time options |
| [feedback.md](feedback.md) | users | The three things we want, and the commands that capture each |
| [known-issues.md](known-issues.md) | users | What we already know |
| [baseline.md](baseline.md) | us | riscv-dv and scaling probes, dv-solve vs SMT, before launch |
| `.github/ISSUE_TEMPLATE/dvs-*.yml` | users | Issue forms: solve failure, slow, build problems |

## Runbook (owner)

Nothing below is committed or pushed yet. In order:

### 1. Verilator topic (`mballance/verilator`)

In `build/dvs-text/verilator-integ` (branch `dvs-integ-next`, 5 commits past
`dvs-integ` at `d79add32c`):

1. Commit the staged test restructuring (`restruct-tests.patch`).
2. Apply and commit `build/dvs-text/verilator-alpha-scope.patch` (the full
   diff of the `verilator-alpha` worktree, branch `dvs-alpha-diag`, on
   `800bd16e2`; notes `alpha-diag-notes.md` and `alpha-scope-notes.md`):
   - `+verilator+solver+stats+<file>` and the `--stats` dv-solve entries;
   - failed `randomize()` keeps plain classes' values;
   - **blocker fix:** V3Scope internal error on `randomize() with` reading a
     non-rand member (unmodified riscv-dv verilates again);
   - `randomize() with` no longer copied into subclasses that add no
     constraints (riscv-dv C++ 309 MB -> 84 MB).
   Optionally also `build/dvs-text/verilator-order-msg.patch` (wording of the
   "too large" message). Sweep on that tree: 378 pass, 3 skip, 0 fail.
3. Push: `git push origin dvs-integ-next:dvs-integ` (a fast-forward).

### 2. dv-solve tag `v0.6.0` (`fvutils/dv-solve`)

In `build/dvs-text/dv-solve-alpha` (branch `alpha-release`, from `main` at
`46ae420`): docs now describe the compiled-in path, and
`__version__.py` `BASE` is `0.6.0`. Patch: `build/dvs-text/dv-solve-alpha-release.patch`.

Also `build/dvs-text/dv-solve-order` (branch `dvs-order-limit`, from `46ae420`,
patch `build/dvs-text/dv-solve-order.patch`, notes `order-notes.md`): long
ordering chains (`a[i] > a[i-1]`, ~4080+ elements) no longer fail; past a
1 GiB trail the call reports "too large". The optional Verilator wording for
that message is `build/dvs-text/verilator-order-msg.patch` (step 1).

1. Commit both branches, merge them into `main`, push `main`.
2. `git tag v0.6.0 && git push origin v0.6.0`. This publishes wheels to PyPI
   (`wheels.yml`); the tag must match `BASE`.

### 3. Recipe (`edapack/verilator-labs-bin`, this repo)

Uncommitted here:
- `build-inputs.yaml`: dv-solve pinned to `tag:v0.6.0` (needs step 2).
- `topics.yaml`: dvs topic configures `--with-default-solver=dvs`, and lists
  the `_dvs`/`_smt` twin tests. (The `labs-topic` skill wants your say-so for
  topic changes; this is it.)
- `scripts/build.sh`: a platform without dv-solve also omits
  `--with-default-solver`, so SMT stays its default.
- Z3 replaces bitwuzla as the bundled SMT solver, built from source per
  target (`CMakeLists.txt` `WITH_Z3`, `build-inputs.yaml` `tag:z3-4.15.4`,
  `build.sh`, `linux-post-install.sh`, `build-local.sh`, pacman script,
  `ci.yml` example; `deps/gmp-*`, `deps/mpfr-*` deleted, the deletion is
  staged). The smoke test checks that the bundled `bin/z3` is the one that
  runs. Plan and evidence: `docs/plan/z3-bundle.md`. aarch64, macOS and
  Windows are checked only by CI.
- `tests/run_smoke_test.sh`: checks that the default back-end is dv-solve
  where it ships (SMT elsewhere), plus explicit `--solver-dvs` and
  `--solver-smt` runs, each proven by the solver log. Passed locally on a
  dvs-default and an SMT-default build.
- `.github/ISSUE_TEMPLATE/`, `docs/launch/`, `docs/plan/alpha-launch-plan.md`.

Then:
1. Commit and push `main`; check that the CI build is green on all three
   platforms (it is a dev build, not a release).
2. Create the labels the issue forms use:
   `gh label create dvs -R edapack/verilator-labs-bin`, and the same for
   `solve-failure`, `performance` and `build`.

### 4. Integrate `labs/2026-02`

`skills/labs-integrate/SKILL.md`, from this repo. The clone is
`packages/verilator`, which another session uses; either coordinate or
pass `--verilator <another clone>`. Expect conflicts: `dvs-integ` is about
170 commits behind `upstream/master`. The skill stops for you to commit the
record and to push the branch, source tag and release tag.

### 5. Check the release, then announce

1. From the published Linux tarball, run the commands in `try-it.md` as
   written (tarball layout, `verilator -V` shows `Solver back-end = dvs`).
   That includes the examples: copy them out of
   `share/verilator/examples/dvs/`, run `make compare` from their top
   directory (all 0 unsat / 0 bad on both back-ends), and check that
   `verilator-labs-examples-<version>.tar.gz` is on the release page.
2. Fill in `<version>` in `announcement.md` and post it.

## Not in this round

dv-solve on macOS and Windows is later; Windows becomes a dvs platform in a
later round (owner, 2026-11-30).

The source tarball (goal 5) is in this round: `scripts/build.sh` makes
`verilator-labs-src-<version>.tar.gz` on the manylinux_2_28_x86_64 leg
(Verilator tree with a generated `configure`, dv-solve, CaDiCaL, `BUILD.md`),
and the release notes name it.

Z3 replacing bitwuzla (goal 3) is in this round after all: the bundled
bitwuzla fails 6 of 244 randomization tests on the SMT back-end, and its macOS
build very likely doesn't run at all (`docs/plan/z3-bundle.md`).
