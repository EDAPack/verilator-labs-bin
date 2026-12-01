# 02-mem-map: eight non-overlapping memory regions

Places eight memory regions in a 1 MB address space, the way a test might
build a random memory map. This is the example where dv-solve is behind: it
still wins, but by far less than it should.

## Constraints

Each region has a base aligned to 256 bytes and a size of 256 B to 16 KB, and
ends at or below 1 MB. Every pair of regions is disjoint, in either order
(`foreach` over all pairs `i < j`). The pairwise constraint ties all sixteen
values together.

## Run

```sh
make                # build and run on dv-solve (the default back-end)
make SOLVER=smt     # the same on the SMT back-end (Z3)
make compare        # both back-ends, several seeds, side by side
```

Each run writes `out/<solver>/values-s<SEED>.csv` with one row per call:
`base0..base7`, then `size0..size7`.

## What to look for

- Both back-ends should report 0 unsat and 0 bad.
- **Speed: where dv-solve is behind.** Compare `ms/call` with the other
  examples. On most of them dv-solve answers in microseconds and is hundreds
  to thousands of times faster than the SMT back-end. Here it takes over a
  millisecond per call and is only about 4x faster. Each call has to place
  sixteen values linked by 28 pairwise either/or constraints, and dv-solve
  does much more work per call on that than on the other examples. We expect
  to do much better, and this is the example we're measuring against. If your
  own constraints show the same pattern (dv-solve close to the SMT back-end, or
  slower), run `make bug-report` and attach the bundle to an issue.
- **Spread.** Look at the distinct-values table. A set of eight disjoint
  regions is easy to find; the question is how widely the bases and sizes
  spread. In our runs dv-solve gave about twice as many distinct bases, and
  about three times as many distinct sizes, as the SMT back-end over the same
  number of calls.
- The slowest call: the SMT back-end's first call includes starting Z3.
