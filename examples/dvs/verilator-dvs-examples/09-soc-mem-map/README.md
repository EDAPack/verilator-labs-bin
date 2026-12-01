# 09-soc-mem-map: SoC regions in a 64 KB space

Four regions (boot, SRAM, peripherals, DMA) laid out in order in a 64 KB address space. Each
has a base, a size and an end, and every field is tied to the others through sums and
orderings: a chain that is hard to sample evenly.

## The constraints

- Each region: base in the lower 40 KB, size from 4 KB to 24 KB, `end == base + size`.
- The regions are in order and do not overlap (`boot_end <= sram_base`, and so on), and the
  last one ends below 64 KB.

## Run it

```
make                  # dvs (default back-end)
make SOLVER=smt       # SMT back-end (Z3)
make compare          # both, 5 seeds, side by side
```

## What to look for

Both back-ends report `bad=0`. The difference is in how the values spread. In
our runs dv-solve gave more distinct values for every field (over 900 of 1000
calls) than the SMT back-end (about 600 to 880 with the bundled Z3 4.15.4).
dv-solve also spread the bases more evenly over their ranges: the SMT back-end
put about one `boot_base` in six at or near 0, and about one base or size in
ten on a multiple of 256. dv-solve was also much faster per call, and the SMT
back-end had occasional slow calls (up to about two seconds).

To see the spread beyond the distinct counts, compare the CSVs, for example the quartiles of
`boot_base`:

```
python3 -c "import csv; v=sorted(int(r['boot_base']) for r in csv.DictReader(open('out/dvs/values-s1.csv'))); \
print([v[len(v)*q//4] for q in (1,2,3)])"
```
