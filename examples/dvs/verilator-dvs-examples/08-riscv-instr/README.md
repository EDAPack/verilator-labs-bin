# 08-riscv-instr: RISC-V instruction encoding

The kind of item an instruction generator randomizes: RV32I/M integer instructions in R-type
(register-register) and I-type (register-immediate) format, with the fields assembled into the
32-bit instruction word.

## The constraints

- `opcode` follows the format: OP (`0110011`) for R-type, OP-IMM (`0010011`) for I-type.
- R-type: `funct7` is `0x00`, `0x20` (only with `funct3` 0 or 5: SUB, SRA) or `0x01` (the M
  extension). For M-extension instructions `rd` differs from both sources. `imm` is 0.
- I-type: shift immediates are legal (`imm[11:5]` is 0 for SLLI, 0 or `0x20` for SRLI/SRAI);
  `funct7` and `rs2` are 0.
- Registers: `rd` is never `x0`; neither `rd` nor `rs1` is `x2`-`x4` (sp, gp, tp), which the
  test environment reserves.
- `word` is the encoded instruction, `{funct7, rs2, rs1, funct3, rd, opcode}` or
  `{imm, rs1, funct3, rd, opcode}`.
- `solve fmt, funct3 before funct7, imm, rs2` picks the format and operation first, so each gets
  a fair share. Without it, every legal encoding is equally likely, and I-type, with its 4096
  immediates, wins almost every call.

`check()` rechecks all of it, including the encoding of `word`.

## Run it

```
make                  # dvs (default back-end)
make SOLVER=smt       # SMT back-end (Z3)
make compare          # both, 5 seeds, side by side
```

## What to look for

- `bad=0` on both back-ends.
- The mix of formats and operations, from the CSV. For example:

  ```
  python3 -c "import csv,collections; r=list(csv.DictReader(open('out/dvs/values-s1.csv'))); \
  print(collections.Counter((x['fmt'], x['funct3']) for x in r))"
  ```

  With dvs, R-type and I-type each get about half the calls, and each `funct3`
  about an eighth of each. The SMT back-end doesn't pick the `solve ... before`
  variables uniformly (see also example 07), and how depends on the Z3 version.
  With the bundled Z3 4.15.4, 92% of calls were R-type and only 4 of the 8
  `funct3` values came up in 3 seeds of 1000 calls; with Z3 4.8.12 about two
  thirds were I-type and R-type ADD/SUB/MUL never came up. Every result is
  still legal, so `check()` does not catch it. The distinct-value table shows
  part of it: fewer `funct3` and far fewer `imm` values on SMT.
- Speed: compare `ms/call`. When we ran it, dvs was much faster per call.
