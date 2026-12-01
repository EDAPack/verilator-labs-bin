# Announcement (soft launch)

Short enough for a GitHub discussion, a mailing-list post or a LinkedIn
post. Fill in `<version>` once the release is tagged. No performance claims
in this round: the point is to find where it breaks.

---

**Try a compiled-in constraint solver for Verilator: dv-solve in Verilator
Labs `<version>` (alpha)**

Verilator Labs `<version>` makes [dv-solve](https://github.com/fvutils/dv-solve)
the default back-end for SystemVerilog `randomize()` on Linux. Instead of
piping each `randomize()` call to an SMT solver as SMT-LIB2, Verilator
translates the constraints when it verilates and calls dv-solve in-process.
dv-solve is a constraint solver built for SystemVerilog-style
randomization.

It passes Verilator's randomization regression and runs riscv-dv unmodified.
It hasn't seen your testbench yet. That's what this release is for.

We'd especially like to hear:
- **Build blow-ups:** dv-solve's constraints are written into the generated
  C++. Does that make your C++ much bigger or slower to compile than with
  `--solver-smt`?
- **Unexpected solve failures:** `randomize()` failing, or values breaking a
  constraint, where the SMT back-end works.
- **Slow solves:** call sites that take far longer than you'd expect.
- **Unsupported errors:** constructs dv-solve doesn't translate yet.

Get it: <https://github.com/edapack/verilator-labs-bin/releases> (Linux
x86_64 and aarch64; `--solver-smt` switches back to the SMT back-end).
How to try it, and what to send:
<https://github.com/edapack/verilator-labs-bin/blob/main/docs/launch/try-it.md>.
Report issues: <https://github.com/edapack/verilator-labs-bin/issues>.

This is an alpha. Expect rough edges, and expect us to move quickly on what
you report.
