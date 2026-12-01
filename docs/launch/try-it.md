# Trying dv-solve in Verilator Labs

Verilator Labs is an experimental Verilator release: upstream Verilator plus
topics that aren't upstream yet. This release's topic is **dv-solve**, a
constraint solver built for SystemVerilog randomization, compiled into
Verilator as the back-end for `randomize()`.

## What changes

Upstream Verilator sends each `randomize()` call to an external SMT solver
(z3, cvc5, bitwuzla) over a pipe, as SMT-LIB2 text, at run time.

With dv-solve:
- Verilator translates each class's constraints at verilation time and writes
  them into the generated C++ as text. The model links dv-solve's runtime and
  calls it in-process. There is no solver process and no `VERILATOR_SOLVER`.
- A construct dv-solve can't handle is a compile-time error
  (`%Error: ... Unsupported: ... with --solver-dvs (the default back-end; use
  --solver-smt)`), not a failure at run time. There is no automatic fallback
  to SMT.
- For the same seed, the values differ from the SMT back-end's. Both are valid
  solutions; neither back-end promises stable values across versions.

## Get it

Linux only for dv-solve in this round (x86_64 and aarch64). The macOS and Windows Labs
builds ship without it and use the SMT back-end, as upstream does.

From the release page,
<https://github.com/edapack/verilator-labs-bin/releases>, take
`verilator-<platform>-<version>.tar.gz` for your platform:

```bash
tar xzf verilator-manylinux_2_28_x86_64-<version>.tar.gz
export PATH=$PWD/verilator/bin:$PATH
verilator --version            # ... labs ...
verilator -V | grep 'Solver back-end'   # Solver back-end = dvs
```

To build it yourself, take `verilator-labs-src-<version>.tar.gz` from the
same page: the Verilator Labs tree plus the dv-solve and CaDiCaL sources the
binaries were built from, with the steps in its `BUILD.md`.

With [IVPM](https://github.com/fvutils/ivpm), name the Labs package instead
of `verilator-bin`:

```yaml
deps:
  - name: verilator
    url: https://github.com/edapack/verilator-labs-bin
    src: gh-rls
```

## Use it

Nothing to turn on: dv-solve is the default back-end in the Linux build.

```bash
verilator --binary top.sv                 # dv-solve
verilator --binary --solver-smt top.sv    # the SMT back-end, with the bundled solver
```

The back-end is chosen per build, for the whole model.

Run-time options:

| Option | What it does |
|---|---|
| `+verilator+seed+<n>` | The seed, as usual. Report it with any problem. |
| `+verilator+solver+file+<file>` | Log every solve: the problem, the seed, the result and the values. |
| `+verilator+solver+stats+<file>` | At the end of the run, one row per `randomize()` call site: calls, failures, total and slowest solve time, problem size. |

## Try the examples

The release includes ready-to-run examples that build each class on both
back-ends and compare them: correctness, time per `randomize()` call, and how
widely the values spread. Copy them out of the install first; they write
their build and results next to the sources:

```bash
cp -r "$(dirname "$(command -v verilator)")/../share/verilator/examples/dvs/verilator-dvs-examples" .
cd verilator-dvs-examples/01-bus-transaction
make                 # dv-solve
make SOLVER=smt      # the SMT back-end
make compare         # both, 5 seeds each, side by side
```

From the top directory, `make compare` runs all of them and writes
`compare.md`. The examples are also on the release page as
`verilator-labs-examples-<version>.tar.gz`. Their `README.md` lists what each
one shows, including one where dv-solve is behind. On macOS and Windows, which
don't have dv-solve yet, they run with `SOLVER=smt` only.

To try your own constraints the same way, copy the `template/` directory and
put your class in it.

## Tell us how it went

See [feedback.md](feedback.md) for what we most want to hear about and what
to send, and [known-issues.md](known-issues.md) for what we already know.
Issues go to <https://github.com/edapack/verilator-labs-bin/issues>; there
are templates for each kind of report.
