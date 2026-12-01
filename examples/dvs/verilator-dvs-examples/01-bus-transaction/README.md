# 01-bus-transaction

A bus burst: a start address, a burst length and a beat size, with the end
address tied to the other fields and kept in range.

```systemverilog
constraint c_end_addr  { end_addr == word_addr + 17'(burst_len); }
constraint c_in_range  { end_addr <= 17'd65535; }
constraint c_beat_fits { 8'(beat_size) <= burst_len; }
```

## Run it

```bash
make                 # dv-solve (the default back-end)
make SOLVER=smt      # the SMT back-end (bundled Z3)
make compare         # both, 5 seeds each, side by side
```

## What to look for

This is the easy case, and the baseline for the other examples. Both
back-ends meet every constraint, and the distinct-values counts are close.

- **Cost per call.** The SMT back-end writes each problem as text and sends it
  to a solver process; dv-solve was given the constraints when the model was
  verilated and solves in-process.
- **Shape, not just count.** Run `make compare` then `make plot`, and open
  `out/plots/hist-burst_len.png`. With Z3, `burst_len` bunches up at 0 and near
  powers of two (the solver's favourite values, shaken up by Verilator's
  random XOR constraints); with dv-solve it is close to flat, as the LRM asks.
  The distinct count can't show this: both reach most values, but not equally
  often.
