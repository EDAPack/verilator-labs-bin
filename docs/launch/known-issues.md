# dv-solve alpha: known issues and limits

Updated 2026-11-29. Report anything not listed here; see
[feedback.md](feedback.md).

## Where it stands

- Every randomization test in Verilator's own regression suite passes with
  dv-solve as the default back-end (`t_constraint*`, `t_randomize*`,
  `t_rand*`, `t_std_randomize*`, plus the dv-solve tests).
- [riscv-dv](https://github.com/chipsalliance/riscv-dv) builds and runs
  unmodified with dv-solve.
- These are small, targeted tests. Real testbenches will find more, which is
  why this is an alpha.

## Platforms

- dv-solve is in the Linux builds only (x86_64 and aarch64). The macOS and Windows Labs
  builds use the SMT back-end, as upstream Verilator does.
- The bundled SMT solver is Z3 4.15.4 (`bin/z3`), on Linux and macOS. The
  Windows build bundles none: put a `z3` on PATH to use `--solver-smt` there.

## By design in this release

- **No fallback to SMT.** A construct dv-solve can't translate is a
  verilation error naming the construct:
  `Unsupported: <construct> with --solver-dvs (the default back-end; use
  --solver-smt)`. `--solver-smt` applies to the whole build, not one class.
- **Different values than SMT** for the same seed. Both are solutions; don't
  compare values across back-ends, compare whether they meet the constraints.
- **Unsatisfied calls list every hard constraint** at the call site, not a
  minimal conflicting set (no unsat core yet).

## Limits that produce a warning at run time

`randomize()` returns 0 with "dv-solve could not solve the constraints of the
randomize() call at ..." when:
- an array is larger than 65535 elements;
- arrays too large to solve together;
- more than 4096 objects in one call;
- more than 65535 stages of `solve before`;
- `solve before` orders the elements of arrays in a circle at the sizes reached
  at run time.

## Constructs still reported Unsupported

Mostly corner cases of arrays of objects and nested arrays, for example:
- `randc` arrays in constraints that span objects;
- some selects through arrays of class handles in other objects, and inner
  `foreach` over another object's array;
- `dist` in a `soft foreach`, or of an element of a nested array;
- expressions wider than 64 bits in some positions, dynamic arrays of values
  wider than 64 bits;
- `items[i-1]` (a neighbouring element) on an array of class handles;
- `$isunbounded()` in some positions, and functions in constraints that dv-solve
  can't inline (these are read as state, with a warning).

The error message names the construct. Send them in: they set the order of
what we support next.

## Known bugs

- **A failed `randomize()` can still change unconstrained rand variables**
  (rand variables no active constraint names) when the class has `rand` class
  handles in the solve, or the call is `randomize() with {...}`. Constrained
  variables, including those of nested objects, keep their values, and
  `post_randomize()` isn't called. Both back-ends. (Plain classes are fixed.)
- **A nested class that also has a `randomize() with` call anywhere** runs its
  `pre_randomize()`/`post_randomize()` twice when randomized through a
  parent, and `post_randomize()` even when the parent's call fails. Both
  back-ends; with dv-solve the nested object is also solved an extra time.
- With `--solver-smt`, `constraint_mode(0)` on a nested object's constraints
  is ignored when the parent solves them.
- **`randc` on unpacked array elements doesn't cycle**: values repeat
  before every value has been seen. Both back-ends.

## Build size

- A `randomize() with {}` is compiled into each subclass of its target class
  that adds its own constraints or rand variables. Deep hierarchies where
  many subclasses add constraints make large C++ (riscv-dv: 84 MB against
  56 MB with `--solver-smt`, one compiler process at 3.3 GB). The size
  grows with call sites × such subclasses: a 64-subclass × 32-site test is
  4.6 MB of C++ against 0.58 MB with SMT. This is the kind of blow-up we want
  to hear about.

## Slow cases we know about

From `baseline.md` (measured before launch):
- thousands of soft constraints in one class (2048: about 0.8 s per call);
- wide arithmetic (a 512-bit multiply: about 0.5 s per call);
- long ordering chains (`a[i] > a[i-1]`): time and memory per call grow
  about N² (4096 elements: about 0.3 s and 270 MB per call; 8192 elements
  is past the solver's memory cap and the call fails with "too large").

The SMT back-end with the bundled Z3 is slower on all of these, or times out.

## The SMT back-end (`--solver-smt`)

The escape hatch has its own bugs, found while measuring. Worth knowing
before you compare the two:
- arrays of rand objects (`rand Item items[]`): the element class's own
  constraints are ignored, and `randomize()` returns 1 with values that break
  them;
- a satisfiable `sum() with` constraint can be reported unsatisfiable;
- an internal error (`V3Scope`) with three levels of rand child objects
  randomized through a derived class;
- Z3 runs out of memory on `unique` over 4096 elements, and does not finish
  in 300 s on ordering chains from about 1,000 elements or on 2048 soft or
  `solve before` constraints;
- unmodified riscv-dv does not build with `--solver-smt` ("Nested array
  element access in global constraint" is unsupported there).
- `sum()` over a dynamic array whose size is random (`arr.size() inside
  {[8:16]}`) is computed over the array as it was before the call, so a
  satisfiable sum is unsat. Sizing the array in `pre_randomize()` avoids it
  (`examples/dvs/verilator-dvs-examples/05-array-sum`);
- `solve ... before` gives the wrong distribution. With `solve mode before
  addr` over a 3-value enum, Z3 4.15.4 never picks one of the modes, and
  4.8.12 picks it half the time, where each should get a third. Every result
  is legal (`07-solve-before-randc`, `08-riscv-instr`).

These are the same with Z3 4.15.4 (bundled) and 4.8.12, so they are in
Verilator's SMT path, not in Z3. (The `solve ... before` skew shows on both,
in different ways.)
