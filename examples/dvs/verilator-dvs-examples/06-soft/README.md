# 06-soft: soft constraints and their priorities

A packet with three fields whose soft constraints conflict, with each other and with hard
constraints. Every other call uses `randomize() with {...}` to override them.

## The constraints

- `len`: hard `len >= 4`. Two softs conflict, `len < 32` and then `len >= 200`. The later
  one has the higher priority (IEEE 1800-2023, 18.5.13.1), so a plain call gives `len >= 200`.
- `burst`: hard `burst <= 8`. The soft `burst == 16` conflicts with it and is dropped. The
  soft `burst > 2` does not conflict and holds, so `burst` lands in 3 to 8.
- `addr`: soft word alignment, `addr[1:0] == 0`.
- The `with` calls add an inline soft, `len inside {[16:31]}`, which beats every soft in the
  class, and an inline hard constraint `addr[1:0] == 2'b10`, which overrides the alignment.

`check()` checks the hard constraints and the soft outcome the LRM defines for each call kind.
The `call` column in the CSV says which kind it was (`plain` or `with`).

## Run it

```
make                  # dvs (default back-end)
make SOLVER=smt       # SMT back-end (Z3)
make compare          # both, 5 seeds, side by side
```

Values are written to `out/<solver>/values-s<seed>.csv`.

## What to look for

- `bad=0` on both back-ends means each one dropped and kept the right softs on every call.
- Spread: within what the softs leave open, `len`, `burst` and `addr` should cover their ranges
  on both back-ends. When we ran it, both gave the same spread.
- Speed: compare `ms/call`. When we ran it, dvs was much faster per call.
