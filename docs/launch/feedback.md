# dv-solve alpha: what to report, and how

This is an early release. We want to find where dv-solve breaks on real
testbenches, and three things matter most. For each one, below are the
numbers or files that let us act on a report without guessing.

The single most useful thing in any report is a **small testcase**: the class
with its constraints and the `randomize()` call, in a `.sv` file that builds
with `verilator --binary`. A link to a public repo works too.

Always include `verilator --version` and, for run-time problems, the seed
(`+verilator+seed+<n>`).

The quickest way to a good report is the examples that come with the release
(`share/verilator/examples/dvs/verilator-dvs-examples`; see
[try-it.md](try-it.md#try-the-examples)). Copy `template/`, put your class in
`example.sv`, and:

```bash
make compare           # both back-ends, side by side: failures, time per call, spread
make bug-report SEED=<n>
```

`make bug-report` writes a `.tar.gz` with your testcase, the Verilator version
and OS, and for both back-ends the build log, the run log, the solver
statistics and a log of every solve. Its `REPORT.md` has the fields the issue
forms ask for. Attach the bundle to the issue. It covers most of what sections
2 and 3 below ask for.

Open issues at <https://github.com/edapack/verilator-labs-bin/issues>. Pick
the template that fits.

## 1. Does the constraint serialization blow up?

dv-solve's constraints are written into the generated C++ as text, one
problem per class and `randomize() with` site. Large `foreach` loops over
fixed-size arrays are unrolled into it. We want to know where that makes the
generated C++, or its compile time, grow out of proportion.

Build the same design both ways and compare:

```bash
verilator --binary --stats -Mdir obj_dvs top.sv  > dvs.log 2>&1
verilator --binary --stats --solver-smt -Mdir obj_smt top.sv > smt.log 2>&1
du -sb obj_dvs obj_smt
# C++ compile time, separately from verilation:
rm -f obj_dvs/*.o obj_smt/*.o
time make -C obj_dvs -f Vtop.mk -j8
time make -C obj_smt -f Vtop.mk -j8
grep 'dv-solve' obj_dvs/Vtop__stats.txt   # problems, and their text bytes
```

Report it if the dv-solve build is much bigger or slower than the SMT one, or
if one class or file dominates (`ls -lS obj_dvs | head` shows the largest
files). Name the constraint that seems to cause it, if you can tell.

Template: **dv-solve: build problems**.

## 2. Unexpected solve failures

Any of these:
- `randomize()` returns 0, with an `UNSATCONSTR` warning or "dv-solve could
  not solve the constraints of the randomize() call at ...", for constraints
  you believe can be met;
- values that break a constraint;
- values that are clearly not random enough, or `dist` weights that are off;
- a crash or hang in `randomize()`.

Check whether the SMT back-end solves the same call: rebuild with
`--solver-smt` and run with the same seed. "SMT solves it, dv-solve doesn't"
is the most useful kind of report.

Capture the problem dv-solve was given:

```bash
./obj_dir/Vtop +verilator+seed+1 +verilator+solver+file+solver.log
```

The log has one entry per solve: the problem, the seed, the result code and
the values. Attach it, or the part for the failing call.

When a call is unsatisfiable, the warning lists every hard constraint at
that call site, not a minimal conflicting set; that's a known limit.

`%Error: ... Unsupported: ... with --solver-dvs` at verilation is a gap, not a
bug, but we want those too. They tell us what to support next. Use the
build-problems template.

Template: **dv-solve: randomize() fails, or gives wrong values**.

## 3. Slow solving

Run with solve statistics:

```bash
./obj_dir/Vtop +verilator+solver+stats+stats.txt
```

`stats.txt` has one row per `randomize()` call site, slowest first, with the
number of calls, OK / UNSAT / other failures, total and slowest solve time in
ms, and the size of the problem (objects, variables, arrays, constraints, and
for dv-solve the bytes of its text):

```
# Verilator solver statistics: Verilator 5.055 ..., seed 5
# site                    solver calls ok unsat fail total_ms max_ms objs vars arrays cons bytes
t/top.sv:21               dvs        4  4     0    0    0.031  0.029    2    3      0    2   360
```

With `--solver-smt` the rows are keyed by the class's first constraint rather
than the call, so a class's `randomize()` and `randomize() with` calls share a
row. Do the same with a `--solver-smt` build and send both. Times only
compare on the same machine.

Tell us the shape of the slow constraints: array sizes, number of objects,
widths, `unique`, `dist`, `solve before`, `foreach` nesting.

Template: **dv-solve: solving is slow**.

## Can't share the code?

Send the stats file, the sizes, and the error text. Or reduce the failing
class to something you can share: the constraint and the variable
declarations it reads are usually enough. The example template is a good shape for the
reduced class: if `make compare` in your copy shows the problem, send that
directory.
