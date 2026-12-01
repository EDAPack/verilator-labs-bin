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
