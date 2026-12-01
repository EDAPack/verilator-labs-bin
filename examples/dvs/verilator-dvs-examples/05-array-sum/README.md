# 05-array-sum: split a budget across a dynamic array

Splits a byte budget across a variable number of packets: a dynamic array
with `size()`, `foreach` and `sum()` constraints, whose size you can scale.

## Constraints

The array holds `n_pkts` lengths, where `n_pkts` is between `SIZE/2` and
`SIZE`; each length is 1..100 (`foreach`), and the lengths add up to exactly
`25*SIZE` (`sum() with (int'(item))`; the cast keeps the sum from wrapping at
8 bits).

The count is picked in `pre_randomize()`, which also sizes the array, and
`len.size() == n_pkts` holds it there. Leaving the size free
(`len.size() inside {[SIZE/2:SIZE]}`) works on dv-solve, but the SMT back-end
then evaluates `sum()` over the array as it was before the call (empty) and
every call fails. Picking the size first runs on both.

## Run

```sh
make                       # build and run on dv-solve (the default back-end)
make SOLVER=smt            # the same on the SMT back-end (Z3)
make compare               # both back-ends, several seeds, side by side
make compare SIZE=64 N=100 # a larger array; no rebuild needed
```

`SIZE` (default 16, use 8 or more) is passed to the simulation as
`+size=<n>`. Each run writes `out/<solver>/values-s<SEED>.csv`:
`size,sum` and the first four elements `e0..e3` per call.

The SMT back-end's time grows quickly with `SIZE`; at `SIZE=64` it takes a
few minutes for 1000 calls, so use a smaller `N` there.

## What to look for

- Both back-ends should report 0 unsat and 0 bad; `sum` should have a single
  value (`25*SIZE`) and `size` should cover `SIZE/2..SIZE`.
- Time per call, and how it grows with `SIZE`: run `make compare` at
  `SIZE=16`, `32` and `64`. In our runs dv-solve stayed around a millisecond
  or less while the SMT back-end grew to hundreds of milliseconds per call.
- Spread of the elements: both back-ends cover 1..100 in each position.
