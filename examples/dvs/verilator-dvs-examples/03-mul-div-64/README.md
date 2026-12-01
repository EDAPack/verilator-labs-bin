# 03-mul-div-64: 64-bit multiply and divide

Picks a 64-bit product and its factors, so that multiplying and dividing
both check out.

## Constraints

`a` is 1 to 2^32-1 and `b` is 1 to 2^16-1; `p == a * b` and `p / b == a`,
all at 64 bits. Wide multiply and divide are among the hardest operations
for a bit-level solver.

## Run

```sh
make                # build and run on dv-solve (the default back-end)
make SOLVER=smt     # the same on the SMT back-end (Z3)
make compare        # both back-ends, several seeds, side by side
```

Each run writes `out/<solver>/values-s<SEED>.csv`: `a,b,p` per call.
The SMT side takes the longest of the examples here (tens of seconds per
1000 calls); use `make compare N=200` for a quicker look.

## What to look for

- Both back-ends should report 0 unsat and 0 bad.
- Time per call: this is where the back-ends differ most. In our runs
  dv-solve took well under a millisecond per call, and the SMT back-end tens
  of milliseconds, with some calls taking seconds.
- Spread of `b`: in our runs dv-solve gave a distinct `b` almost every call,
  while the SMT back-end repeated a much smaller set of `b` values.
