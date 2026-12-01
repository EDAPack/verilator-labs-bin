# Plan: Verilator dv-solve examples (`examples/dvs/verilator-dvs-examples`)

Ready-to-run randomization examples that ship with Labs releases. They back the blog series
(`docs/blog/dvs-series-outline.md`: "Examples that highlight the difference", plots P1-P3) and
show users a structure for feedback: run an example, or your own code in the same shape, both
ways, and attach the output to an issue.

## Goals

- Each example runs with one command on a Labs install (`verilator` on `PATH`), on both
  back-ends: `--solver-dvs` (default) and `--solver-smt` (bundled Z3).
- Each prints whether every result met the constraints, time per `randomize()` call, and how
  well the values spread; a script compares the two back-ends side by side.
- Plain SystemVerilog and Make; Python 3 stdlib for the comparison. Plots are optional
  (matplotlib, if installed).
- A user can copy an example directory, drop in their own class, and get the same report, plus a
  bundle (`make bug-report`) to attach to an issue.
- Self-contained: no dependency on this repo's build or on dv-solve's simbench.

## Layout

```
examples/dvs/verilator-dvs-examples/
  README.md            what, prerequisites, quick start, examples table, feedback
  Makefile             all examples: run, compare, clean
  common/
    example.mk         included by each example: build/run per SOLVER, compare, bug-report
    ex_pkg.sv          loop, checks, CSV of values, summary line
  scripts/
    compare.py         both back-ends x seeds -> table (stdlib only) + summary.md
    plot.py            optional plots from the same CSVs (matplotlib)
    bug_report.sh      versions + sources + solver log + stats -> tar.gz
  NN-name/
    README.md          what it shows, what to look for
    example.sv         class under test + `module top` using ex_pkg
    Makefile           include ../common/example.mk
```

Timing comes from `+verilator+solver+stats+<file>` (per-site solver time, both back-ends) and
the script's wall time for the whole run (shows Z3 process start-up).

## Examples

| # | Dir | Shows | Source idea |
|---|---|---|---|
| 01 | `01-bus-transaction` | Familiar item, close to a tie: the comparison is honest | simbench `bus_transaction` |
| 02 | `02-mem-map` | Non-overlapping regions: spread of bases | simbench `nonoverlap_regions_8` |
| 03 | `03-mul-div-64` | 64-bit multiply/divide: speed and spread | simbench `mul_div_64` |
| 04 | `04-dist-state` | `dist` with weights from state: exact weights | outline |
| 05 | `05-array-sum` | Dynamic array, `size()`, `foreach`, `sum`; `SIZE=` scales | outline P5 |
| 06 | `06-soft` | Soft constraints with priorities, overridden by `with` | outline post 3 |
| 07 | `07-solve-before-randc` | `solve ... before`, `randc` cycling | outline post 3 |
| 08 | `08-riscv-instr` | Instruction-encoding constraints | simbench `riscv_instr_rtype` |
| 09 | `09-soc-mem-map` | Where dv-solve is behind (fewer distinct values) | simbench `soc_mem_map` |

Each must verilate on both back-ends with the 2026.02 launch build (no `Unsupported` on dvs);
if a construct isn't supported, change the example and note it in known issues if it matters.

## Steps

1. Plan (this file).
2. Common harness (`ex_pkg.sv`, `example.mk`, `compare.py`) and example 01; verify both
   back-ends with `build/dvs-text/verilator-launch` and Z3.
3. Examples 02-09.
4. `plot.py`, `bug_report.sh`, top-level README and Makefile.
5. Full run on the launch build; record results in Status; link from `docs/launch/try-it.md`,
   `feedback.md` and the blog outline.
6. Release packaging: ship the directory with Labs releases (`build.sh`: tarball
   `verilator-labs-examples-<version>.tar.gz` on the release page). Owner decides if it also goes
   inside the binary tarball (`share/verilator/examples/dvs`).

## Status

- 2026-12-01: plan written. Local toolchain: `build/dvs-text/verilator-launch/bin/verilator`
  (dvs default, `VERILATOR_SOLVER=z3 --in`), `/usr/bin/z3`. matplotlib is not installed
  system-wide.
- 2026-12-01: step 2 done: `common/ex_pkg.sv`, `common/example.mk`, `scripts/compare.py`,
  example 01 pass on both back-ends (01: dvs ~0.0007 ms/call, smt ~1.2 ms/call, similar spread).
  Step 4 done: `scripts/plot.py` (untested here: no matplotlib), `scripts/bug_report.sh`
  (`make bug-report`, 100 calls, ~100 KB), `template/`, top `README.md` and `Makefile`,
  `.gitignore`. Step 6 done in the recipe: `build.sh` `make_examples_tarball` (same leg as the
  source tarball; `git archive HEAD examples`, so only committed files ship). Step 3: two agents
  writing 02-05 and 06-09.
- 2026-12-01: step 3 done: 02-09 written (agents), all 9 pass `make compare SEEDS=3` on the
  launch build with bundled Z3 4.15.4: 0 unsat, 0 bad on both back-ends; dvs faster per call
  on every example (4.3x on 02-mem-map to ~59000x on 03-mul-div-64). Results:
  `docs/plan/dvs-examples/compare-2026-12-01.md`. All examples build with no warnings
  (`do_randomize()` now returns int; 01 width casts).
  Findings: two SMT back-end bugs added to `docs/launch/known-issues.md`: `sum()` over a
  randomly sized dynamic array is unsat (05 sizes the array in `pre_randomize()`);
  `solve ... before` skews the distribution (07: Z3 4.15.4 never picks SMALL; 08: 92% R-type).
  09-soc-mem-map no longer shows dvs behind (dvs 930-980 distinct vs Z3 600-880); blog
  outline marked out of date. Open: an honest "dvs is behind" example; owner: examples also
  inside the binary tarball? Step 5 (links from try-it/feedback, blog) not done.
- 2026-12-01: owner: 02-mem-map is the "dvs is behind" example (only ~4x faster than Z3; should be
  much more). 02 README, top README and blog outline say so; 09 is now just the chained memory
  map (spread). Open: examples inside the binary tarball? (owner); step 5 links.
- 2026-12-01: owner: bundle the examples in the binary release too. `build.sh` `bundle_examples`
  puts `examples/dvs` at `share/verilator/examples/dvs/verilator-dvs-examples` on every leg
  (committed files only); the separate examples tarball stays. `try-it.md` (Try the examples),
  `feedback.md` (template + `make bug-report`), launch runbook step 5 updated. Untested until a
  CI build. Left: link from the blog post when drafted.
- 2026-12-01: step 5 blog link done: post 1 (`docs/blog/post-1-randomization-solver.md`) is built
  on these examples; figures from `docs/blog/post-1/make_figures.py`. Rerun on the launch build
  with Z3 4.15.4 (3 seeds): all 0 unsat / 0 bad; dvs 4.6x (02) to ~63000x (03) faster.
