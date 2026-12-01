# Verilator dv-solve examples

Ready-to-run SystemVerilog randomization examples for
[Verilator Labs](https://github.com/edapack/verilator-labs-bin). Each one runs
the same class on both of Verilator's randomization back-ends and compares
them:

- **dv-solve** (`--solver-dvs`, the default in Labs on Linux): a constraint
  solver built for SystemVerilog randomization. Verilator hands it the
  constraints when the model is verilated, and the model calls it in-process.
- **SMT** (`--solver-smt`, upstream Verilator's back-end): each `randomize()`
  call is written as SMT-LIB2 text and sent to an external solver process (Z3,
  bundled with Labs).

Use them to see the difference, as a starting point for your own code, and
as the shape of a good bug report.

## What you need

- A Verilator Labs release on `PATH` (Linux x86_64 or aarch64 for dv-solve):

  ```bash
  verilator --version                       # ... labs ...
  verilator -V | grep 'Solver back-end'     # Solver back-end = dvs
  ```

  The macOS and Windows Labs builds don't have dv-solve yet; there the
  examples run with `SOLVER=smt` only.
- `make`, a C++ compiler (what Verilator needs anyway), and Python 3 for the
  comparison. Plots need matplotlib (`pip install matplotlib`); nothing else
  does.

## Quick start

```bash
cd 01-bus-transaction
make                 # build and run on dv-solve: 1000 randomize() calls
make SOLVER=smt      # the same on the SMT back-end
make compare         # both back-ends, 5 seeds each, side by side
```

Or all examples at once from this directory: `make`, `make compare`
(writes `compare.md`), `make plot`.

Each run prints one line,

```
EXAMPLE 01-bus-transaction calls=1000 unsat=0 bad=0
```

followed by the solver statistics for each `randomize()` call site. `unsat` counts
calls where `randomize()` failed; `bad` counts results that the testbench's own
check found breaking a constraint. Both should be 0.

## The examples

| Example | What it shows |
|---|---|
| [01-bus-transaction](01-bus-transaction/) | A familiar item with linked fields. The easy case: a baseline for the rest |
| [02-mem-map](02-mem-map/) | Eight aligned, non-overlapping memory regions. Where dv-solve is behind: only about 4x faster than Z3 |
| [03-mul-div-64](03-mul-div-64/) | 64-bit multiply and divide: hard for a bit-vector solver, on both speed and spread |
| [04-dist-state](04-dist-state/) | `dist` with weights that depend on the object's state |
| [05-array-sum](05-array-sum/) | Dynamic array with `size()`, `foreach` and `sum()`; `SIZE=` scales it |
| [06-soft](06-soft/) | Soft constraints with priorities, overridden by `randomize() with` |
| [07-solve-before-randc](07-solve-before-randc/) | `solve ... before` and `randc`; the SMT back-end gets the `solve ... before` distribution wrong |
| [08-riscv-instr](08-riscv-instr/) | RISC-V instruction-encoding constraints |
| [09-soc-mem-map](09-soc-mem-map/) | A chained SoC memory map: how evenly the regions spread |
| [template](template/) | A skeleton for your own example |

## Reading the comparison

`make compare` builds the example twice, runs each build for seeds 1 to 5
(`SEEDS=`) with 1000 calls (`N=`), and prints:

- **Unsat, Bad**: as above, summed over the seeds.
- **ms/call**: solver time per `randomize()` call, from
  `+verilator+solver+stats+<file>`. For the SMT back-end it includes writing
  the problem, the round trip to the solver process, and reading the answer.
- **Slowest call**: on the SMT back-end this is usually the first call, which
  starts the solver process.
- **Wall s/run**: the whole run, as seen from outside.
- **Seeds differ**: whether different seeds gave different values.
- **Distinct values per field**: how many different values each field took in
  a run. More is better when the constraints allow it: it is how much of the
  legal space your tests reach. It doesn't show how *evenly* the values come:
  for that, look at the histograms from `make plot`.

The two back-ends give different values for the same seed. Both are legal
solutions. Neither back-end promises the same values across versions.

Results are in each example's `out/`: `out/<solver>/values-s<seed>.csv` (every
result), `stats-s<seed>.txt`, the run and build logs, and `out/compare.md` /
`compare.json`. `make plot` draws value histograms and distinct values against
calls for each field, and with all examples, `time-per-call.png`.

## Each example

```
NN-name/
  example.sv   the class under test, a bench class that checks and prints it, module top
  Makefile     include ../common/example.mk
  README.md    what it shows and what to look for
```

`common/ex_pkg.sv` has the loop all examples share: `+n=<calls>`, a check of
every result, the CSV of values (`+csv=<file>`), and the summary line.
`common/example.mk` has the targets. Make variables: `SOLVER` (dvs or smt),
`N`, `SEED`, `SEEDS`, `JOBS` (Verilator's `-j`, default 4), `VERILATOR`, `VFLAGS`
(extra Verilator flags).

`make log` also writes every solve (the problem, the seed, the result and the
values) to `out/<solver>/solver-s<seed>.log`.

## Your own code

Copy [template](template/), put your class in `example.sv` and fill in the
four functions of `bench`. You then get the same run, comparison and bug-report
targets for your own constraints.

## Tell us how it went

We want to hear about three things: constraints dv-solve doesn't support or
gets wrong, calls that are slow, and values that don't spread the way you
expect.

```bash
make bug-report SEED=<n>
```

writes `bug-report-<example>-<date>.tar.gz`: the Verilator version and OS, the
sources, and for both back-ends the build log, run log, solver statistics and a
log of every solve (100 calls; `BUG_N=` to change). Fill in `REPORT.md` inside
it and attach it to an issue at
<https://github.com/edapack/verilator-labs-bin/issues>. There is a form for
each kind of report.
