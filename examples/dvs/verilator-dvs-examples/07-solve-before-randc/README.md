# 07-solve-before-randc: `solve ... before` and `randc`

Two ordering features in one small class.

## The constraints

- `mode` is an enum (`SMALL`, `MEDIUM`, `LARGE`) that sets the window `addr` lands in:
  `SMALL` gives `addr < 16`, `MEDIUM` gives `addr < 4096`, `LARGE` any 16-bit value.
  Without an ordering every `(mode, addr)` solution is equally likely, so `LARGE` would win
  about 94% of calls and `SMALL` almost none. `solve mode before addr` picks `mode` first,
  uniformly, so each mode should get about a third of the calls.
- `tag` is a 4-bit `randc`: it must take all 16 values before any repeats. The bench checks
  this across calls; a value repeated within a cycle of 16 calls counts as `bad`.

The CSV has `mode`, `addr` and `tag`. The run log also has a line with the mode counts:

```
grep MODES out/*/run-s*.log
```

## Run it

```
make                  # dvs (default back-end)
make SOLVER=smt       # SMT back-end (Z3)
make compare          # both, 5 seeds, side by side
```

## What to look for

- `bad=0`: the windows held and `tag` cycled correctly on both back-ends.
- The `MODES` line. With dvs, each mode gets about a third of the calls, as
  `solve mode before addr` asks. The SMT back-end doesn't pick `mode` uniformly,
  and how it gets it wrong depends on the Z3 version: with the bundled Z3 4.15.4,
  `SMALL` never came up in 3 seeds of 1000 calls (about half each for `MEDIUM`
  and `LARGE`); with Z3 4.8.12, `SMALL` got about half. `check()` cannot see
  this, because every result is legal.
- `addr` spread: compare the distinct `addr` values. The mode split above
  decides which windows `addr` is drawn from.
- Speed: compare `ms/call`. When we ran it, dvs was much faster per call.
