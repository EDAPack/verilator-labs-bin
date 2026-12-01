# Plan: dvs alpha soft launch (Labs 2026.02)

Status file for the soft launch of dv-solve in Verilator Labs. A fresh session can pick up from
here. The release itself follows `docs/plan/labs-2026-02-plan.md` (steps 2-6) and
`skills/labs-integrate/SKILL.md`.

## Goal (owner, 2026-11-29)

A soft launch: people try `--solver-dvs` (on by default in Labs) on their own code and tell us:
- whether the constraint serialization (the text form) blows up: compile time, generated C++ size;
- unexpected solve failures (UNSAT or "could not solve" where SMT succeeds, or crashes);
- cases where solving is really slow.

We step forward from there; no performance claims in this round.

## Ground rules

- No commit or push without the owner's explicit instruction. Everything below is staged or in
  worktrees; the owner runs the push and tag sequence in the launch kit's runbook.
- Don't touch `packages/verilator`, `packages/dv-solve`, `build/dvs-fix`, `build/dvs-local`
  (another session's). Work in `build/dvs-text/*` worktrees.
- Caps: 2 agents, `make -j8`, `driver.py -j8`, `ulimit -v 16000000`, logs to files.

## Readiness items

| # | Item | Status | Where |
|---|---|---|---|
| R1 | Push `dvs-integ-next` (5 commits + staged test restructuring) and merge into `dvs-integ` | owner | runbook |
| R2 | dv-solve tag at or after `46ae420`; Labs pins the tag | prepared: `build/dvs-text/dv-solve-alpha` (branch `alpha-release`) bumps BASE to 0.6.0; `build-inputs.yaml` pins `tag:v0.6.0`. Owner tags | runbook |
| R3 | Labs 2026.02: default dvs, smoke test both back-ends; integrate `labs/2026-02`; record; tag | recipe done, uncommitted (`topics.yaml`, `scripts/build.sh`, `tests/run_smoke_test.sh`; smoke passed locally on dvs- and SMT-default builds). Z3 replaces bitwuzla (R14). Source tarball deferred. Integrate + tag after R1-R2 | `labs-2026-02-plan.md`, kit runbook |
| R4 | dvs default in Labs (`--with-default-solver=dvs`, `--solver-smt` escape hatch) | decided 2026-11-27; topic change approved by owner 2026-11-30 | recipe |
| R5 | dv-solve docs describe the in-process path, not the SMT-LIB pipe | done, uncommitted (`dv-solve-alpha`, patch `build/dvs-text/dv-solve-alpha-release.patch`) | guide, quickstart, index, problem-buffer status |
| R6 | Failed `randomize()` changes rand variables reached through rand handles (both solvers) | partly fixed, uncommitted (`verilator-alpha`, branch `dvs-alpha-diag`, `verilator-alpha-diag.patch`, notes `alpha-diag-notes.md`): plain classes fixed; with rand handles or `randomize() with` unconstrained vars still change (needs object-tree save/restore), in known issues. Found 2 more (nested pre/post_randomize twice; SMT ignores nested constraint_mode(0)), in known issues | Verilator worktree |
| R7 | Issue templates on `edapack/verilator-labs-bin` | done, uncommitted (3 forms + config); labels to create (owner) | `.github/ISSUE_TEMPLATE/` |
| R8 | Linux only for dvs, stated up front | done | kit |
| R9 | Diagnostics users can attach: per-site solve stats (calls, failures, time) | done, uncommitted, same patch: `+verilator+solver+stats+<file>` (dvs and SMT), `--stats` dv-solve problems/text bytes. Sweep 373 pass, 1 skip | Verilator worktree |
| R10 | Real-testbench smoke test, dvs vs SMT | done: `docs/launch/baseline.md`, repros `build/dvs-text/baseline/repro/` | |
| R11 | **Blocker:** unmodified riscv-dv fails to verilate on dvs: V3Scope internal error, `randomize() with` reading a non-rand member + subclass constraint. Regression since 6990f2a0b | fixed, uncommitted (`verilator-alpha-scope.patch`, full worktree diff): cause 8b9bdd736 copies of the with-clause kept unqualified non-rand member refs. New `t_randomize_with_member` + twins. riscv-dv unmodified: 3 tests seed 1 pass | `repro/scope/` |
| R12 | `randomize() with` copied into every subclass: riscv-dv C++ 310 MB vs 56 MB, 6.1 GB per compiler process | partly fixed, same patch: subclasses adding no constraints reuse the parent's method (riscv-dv 309 -> 84 MB, peak 5.8 -> 3.3 GB, identical .S). Sites + classes scaling: design in `alpha-scope-notes.md`, 3-5 days, after launch. `t_randomize_with_derived` + twins. Sweep 378 pass / 3 skip / 0 fail | `repro/subclass-replication/` |
| R13 | dvs fails `a[i] > a[i-1]` at ~4080+ elements with no reason; N² time | fixed, uncommitted: `dv-solve-order` (branch `dvs-order-limit`), `dv-solve-order.patch`, `order-notes.md`: B61 trail cap per level + 1 GiB whole-trail cap -> TOO_LARGE. 4096 solves; 8192 = clear message. N² per-call cost not fixed (options in notes). ctest 51/51; pytest same 35 pre-existing fails before/after. Goes into v0.6.0 | `repro/dvs-order-4k/` |
| R14 | Bundled SMT solver: bitwuzla fails 6/244 randomization tests, macOS bundle likely broken. Switch to Z3 | recipe done, uncommitted: Z3 4.15.4 built from source per target (`docs/plan/z3-bundle.md`). Local: manylinux2014 z3 build ok; manylinux_2_28 full build + smoke see status. aarch64/macOS/Windows: CI only | recipe |

## Launch kit (`docs/launch/`)

| File | Contents | Status |
|---|---|---|
| `README.md` | Index and the owner's runbook (push, tag, release, announce order) | draft |
| `announcement.md` | Soft-launch note | draft |
| `try-it.md` | Install, turn on/off, what changed vs SMT | draft (tarball layout to check on the release) |
| `feedback.md` | The three things we want, how to capture each (diagnostics) | draft |
| `known-issues.md` | Limits and known bugs | draft |
| `baseline.md` | riscv-dv and probes, dvs vs SMT | agent |

## Status

- 2026-11-29: plan written.
- 2026-11-29: R2, R3 (recipe), R5, R7, R8 done uncommitted; kit drafted. Every upstream randomization
  test now passes on a dvs-default build (the 3 that failed in `integ-regress.log` pass in
  `restruct-dvs.log`). Waiting on the agents for R6, R9, R10.
- 2026-11-29: R6 partly fixed, R9 done (`verilator-alpha-diag.patch`). Baseline done; found blocker R11,
  blow-up R12, cliff R13; agents on R11+R12 (Verilator) and R13 (dv-solve). Known issues updated with
  the rest (randc arrays, slow cases, SMT back-end bugs).
- 2026-11-29: R11 fixed, R12 partly fixed, R13 fixed. Kit final pending owner review. Next: owner runs the
  kit runbook (`docs/launch/README.md`): commit/push Verilator, dv-solve v0.6.0, recipe; then integrate
  labs/2026-02 and tag.
- 2026-11-29: R14: owner chose Z3 built from source per target; recipe changed (uncommitted).
- 2026-11-30: owner approved dvs default (R4) and the source tarball for the launch; Windows dvs later.
  Source tarball done (`build.sh` `make_source_tarball`), built from scratch per its BUILD.md in
  manylinux_2_28: dvs default, smoke passed (`build/srctar-test/`). That run found the smoke test's
  SMT check also matched dv-solve logs (both log `(check-sat)`); fixed: SMT logs must have no
  `; seed N, result N` line, and the default is taken from `verilator -V`. Agent on the combined
  sweep + Z3 4.15.4 re-baseline.
- 2026-11-30: launch combination (3 Verilator patches + dv-solve 0.6.0 with both branches) swept together:
  393 pass / 46 skip (`_dvs` twins) / 0 fail, +8 `--vltmt` pass; dv-solve ctest 51/51
  (`build/dvs-text/launch-notes.md`). Baseline re-measured against bundled Z3 4.15.4
  (`docs/launch/baseline.md`): riscv-dv runs 216x faster on dvs, 1.5x the C++, 1.6x verilate time.
  Known issues updated. Everything is ready for the owner's commit/push/tag sequence.
