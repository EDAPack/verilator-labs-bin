#!/usr/bin/env python3
"""Run examples on both solver back-ends and compare them.

For each example directory: build it with --solver-dvs and --solver-smt, run
it for several seeds, and report per back-end:
  - results: randomize() calls, failures (unsat), results that broke a constraint
  - speed:   solver time per call (from +verilator+solver+stats), and the
             wall time of each run (includes the SMT solver's start-up)
  - spread:  distinct values per field per run, averaged over the seeds, and
             whether different seeds gave different values

Writes <example>/out/compare.json (read by plot.py) and prints a table.
With several examples it also writes ./compare.md. Python 3 standard library only.

  compare.py [--n N] [--seeds S] [--solvers dvs,smt] DIR [DIR ...]
"""

import argparse
import csv
import json
import os
import re
import subprocess
import sys
import time

EXAMPLE_RE = re.compile(r"^EXAMPLE (\S+) calls=(\d+) unsat=(\d+) bad=(\d+)", re.M)


def run_make(d, args, log):
    with open(log, "w") as f:
        return subprocess.run(["make", "-C", d] + args, stdout=f,
                              stderr=subprocess.STDOUT).returncode


def first_error(path):
    try:
        with open(path) as f:
            for line in f:
                if line.startswith("%Error"):
                    return line.strip()
    except OSError:
        pass
    return "build failed"


def parse_stats(path):
    """Sum calls and solver time over all call sites in a stats file."""
    calls = 0
    total_ms = 0.0
    max_ms = 0.0
    with open(path) as f:
        for line in f:
            if line.startswith("#") or not line.strip():
                continue
            cols = line.split()
            # site solver calls ok unsat fail total_ms max_ms ...
            calls += int(cols[2])
            total_ms += float(cols[6])
            max_ms = max(max_ms, float(cols[7]))
    return calls, total_ms, max_ms


def read_values(path):
    with open(path) as f:
        rows = list(csv.reader(f))
    return rows[0], rows[1:]


def run_solver(d, solver, args):
    out = os.path.join(d, "out", solver)
    os.makedirs(out, exist_ok=True)
    common = ["SOLVER=" + solver, "VERILATOR=" + args.verilator, "JOBS=" + str(args.jobs)]
    res = {"solver": solver, "runs": []}
    if run_make(d, ["build"] + common, os.path.join(out, "make-build.log")) != 0:
        res["error"] = first_error(os.path.join(out, "build.log"))
        return res
    for seed in range(1, args.seeds + 1):
        t0 = time.monotonic()
        rc = run_make(d, ["run", "N=%d" % args.n, "SEED=%d" % seed] + common,
                      os.path.join(out, "make-run-s%d.log" % seed))
        wall = time.monotonic() - t0
        run_log = os.path.join(out, "run-s%d.log" % seed)
        text = open(run_log).read() if os.path.exists(run_log) else ""
        m = EXAMPLE_RE.search(text)
        if rc != 0 or not m:
            res["error"] = "run failed (seed %d): see %s" % (seed, run_log)
            return res
        name, calls, unsat, bad = m.group(1), int(m.group(2)), int(m.group(3)), int(m.group(4))
        scalls, sms, smax = parse_stats(os.path.join(out, "stats-s%d.txt" % seed))
        values = os.path.join(out, "values-s%d.csv" % seed)
        header, rows = read_values(values)
        distinct = {h: len(set(r[i] for r in rows)) for i, h in enumerate(header)}
        res["name"] = name
        res["runs"].append({
            "seed": seed, "calls": calls, "unsat": unsat, "bad": bad,
            "solver_calls": scalls, "solver_ms": sms, "solver_max_ms": smax,
            "wall_s": wall, "distinct": distinct, "values": os.path.relpath(values, d),
            "first": rows[0] if rows else None,
        })
    return res


def summarize(res):
    runs = res["runs"]
    if not runs:
        return None
    n = len(runs)
    calls = sum(r["calls"] for r in runs)
    scalls = sum(r["solver_calls"] for r in runs) or 1
    fields = list(runs[0]["distinct"])
    return {
        "calls": calls,
        "unsat": sum(r["unsat"] for r in runs),
        "bad": sum(r["bad"] for r in runs),
        "ms_per_call": sum(r["solver_ms"] for r in runs) / scalls,
        "max_ms": max(r["solver_max_ms"] for r in runs),
        "wall_s": sum(r["wall_s"] for r in runs) / n,
        "distinct": {f: sum(r["distinct"][f] for r in runs) / n for f in fields},
        "seeds_differ": len(set(tuple(r["first"] or ()) for r in runs)) == n if n > 1 else None,
    }


def fmt_ms(ms):
    return "%.3g" % ms


def report(d, results, args):
    lines = []
    name = next((r.get("name") for r in results if r.get("name")), os.path.basename(os.path.abspath(d)))
    lines.append("### %s" % name)
    lines.append("")
    lines.append("%d calls x %d seeds per back-end." % (args.n, args.seeds))
    lines.append("")
    lines.append("| Back-end | Unsat | Bad | ms/call | Slowest call (ms) | Wall s/run | Seeds differ |")
    lines.append("|---|---|---|---|---|---|---|")
    sums = {}
    for r in results:
        if "error" in r:
            lines.append("| %s | %s | | | | | |" % (r["solver"], r["error"].replace("|", "\\|")))
            continue
        s = summarize(r)
        sums[r["solver"]] = s
        lines.append("| %s | %d | %d | %s | %s | %.3g | %s |" % (
            r["solver"], s["unsat"], s["bad"], fmt_ms(s["ms_per_call"]), fmt_ms(s["max_ms"]),
            s["wall_s"], {True: "yes", False: "no", None: "-"}[s["seeds_differ"]]))
    if "dvs" in sums and "smt" in sums and sums["dvs"]["ms_per_call"] > 0:
        dvs, smt = sums["dvs"]["ms_per_call"], sums["smt"]["ms_per_call"]
        lines.append("")
        if smt >= dvs:
            lines.append("Solver time per call: dvs is %.1fx faster than smt." % (smt / dvs))
        else:
            lines.append("Solver time per call: dvs is %.1fx slower than smt." % (dvs / smt))
    if sums:
        fields = list(next(iter(sums.values()))["distinct"])
        solvers = list(sums)
        lines.append("")
        lines.append("Distinct values per field in %d calls (mean over seeds):" % args.n)
        lines.append("")
        lines.append("| Field | " + " | ".join(solvers) + " |")
        lines.append("|---|" + "---|" * len(solvers))
        for f in fields:
            lines.append("| %s | %s |" % (f, " | ".join("%.0f" % sums[s]["distinct"][f] for s in solvers)))
    lines.append("")
    return "\n".join(lines), sums


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dirs", nargs="+")
    ap.add_argument("--n", type=int, default=1000, help="randomize() calls per run")
    ap.add_argument("--seeds", type=int, default=5, help="seeds 1..S")
    ap.add_argument("--solvers", default="dvs,smt")
    ap.add_argument("--verilator", default=os.environ.get("VERILATOR", "verilator"))
    ap.add_argument("--jobs", type=int, default=4, help="verilator -j")
    args = ap.parse_args()

    md = []
    failed = False
    for d in args.dirs:
        print("== %s" % d, file=sys.stderr, flush=True)
        results = [run_solver(d, s, args) for s in args.solvers.split(",")]
        text, sums = report(d, results, args)
        failed |= any("error" in r or (sums.get(r["solver"]) or {}).get("bad") for r in results)
        with open(os.path.join(d, "out", "compare.json"), "w") as f:
            json.dump({"n": args.n, "seeds": args.seeds, "results": results,
                       "summary": sums}, f, indent=1)
        with open(os.path.join(d, "out", "compare.md"), "w") as f:
            f.write(text)
        print(text, flush=True)
        md.append(text)
    if len(args.dirs) > 1:
        with open("compare.md", "w") as f:
            f.write("# dvs vs smt\n\n" + "\n".join(md))
        print("Written: compare.md", file=sys.stderr)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
