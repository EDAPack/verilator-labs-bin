# 04-dist-state: `dist` weights that follow the object's state

A transaction whose mix of kinds changes over the run: the weights of a
`dist` are expressions of a non-random field, `stress`, which the bench sets
before each call (cycling 0, 1, 2, 3).

## Constraints

`kind dist { READ := 8-2*stress, WRITE := 8-2*stress, ATOMIC := 1+stress,
ERROR := stress }`, so at stress 0 there are no errors and at stress 3 atomics
are the most likely kind. Hard constraints: `len` is 1..64, an atomic is
1, 2, 4 or 8 bytes, and an error is 1 byte. `check()` verifies only the hard
constraints; a `dist` shapes the distribution, and no single result breaks it.

## Run

```sh
make                # build and run on dv-solve (the default back-end)
make SOLVER=smt     # the same on the SMT back-end (Z3)
make compare        # both back-ends, several seeds, side by side
```

Each run writes `out/<solver>/values-s<SEED>.csv`: `stress,kind,len` per call.

## Checking the weights

The distinct-values table can't show a distribution, so compare the observed
share of each kind, per stress level, with the weights:

```python
import csv, collections, sys
W = {"READ": lambda s: 8 - 2*s, "WRITE": lambda s: 8 - 2*s,
     "ATOMIC": lambda s: 1 + s, "ERROR": lambda s: s}
count = collections.Counter()
for r in csv.DictReader(open(sys.argv[1])):
    count[int(r["stress"]), r["kind"]] += 1
for s in range(4):
    n = sum(count[s, k] for k in W)
    tot = sum(w(s) for w in W.values())
    print(s, "  ".join("%s %.2f/%.2f" % (k, count[s, k] / n, W[k](s) / tot) for k in W))
```

Save it as `weights.py` and run `python3 weights.py out/dvs/values-s1.csv`
(and the same for `out/smt`). Each entry is observed/expected share. With
250 calls per stress level, expect differences of a few points; use
`make run N=20000` for a closer match.

## What to look for

- Both back-ends should report 0 unsat and 0 bad, and the observed shares
  should follow the weights as `stress` changes, including no `ERROR` at
  stress 0. In our runs both back-ends matched the weights to within noise.
- Time per call: a small problem, so the cost of each call is mostly
  overhead. In our runs dv-solve was a few microseconds per call and the SMT
  back-end close to a millisecond.
