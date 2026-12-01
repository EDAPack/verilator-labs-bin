#!/usr/bin/env python3
"""Plot the results of compare.py. Needs matplotlib (pip install matplotlib).

For each example directory (after `make compare`), writes to <example>/out/plots/:
  - hist-<field>.png      value histograms of one run (seed 1), dvs and smt
  - distinct-<field>.png  distinct values seen against the number of calls
With several directories it also writes ./time-per-call.png: solver time per
randomize() call for each example, dvs and smt, on a log scale.

  plot.py DIR [DIR ...]
"""

import csv
import json
import os
import sys

try:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
except ImportError:
    sys.exit("plot.py needs matplotlib: pip install matplotlib")

COLORS = {"dvs": "#1f77b4", "smt": "#ff7f0e"}


def load(d):
    path = os.path.join(d, "out", "compare.json")
    if not os.path.exists(path):
        sys.exit("%s: no results; run `make compare` there first" % d)
    with open(path) as f:
        return json.load(f)


def read_columns(path):
    with open(path) as f:
        rows = list(csv.reader(f))
    header, rows = rows[0], rows[1:]
    return {h: [r[i] for r in rows] for i, h in enumerate(header)}


def as_numbers(values):
    try:
        return [int(v) for v in values]
    except ValueError:
        return None


def plot_example(d, data):
    out = os.path.join(d, "out", "plots")
    os.makedirs(out, exist_ok=True)
    runs = {r["solver"]: r["runs"][0] for r in data["results"] if r.get("runs")}
    if not runs:
        return
    cols = {s: read_columns(os.path.join(d, r["values"])) for s, r in runs.items()}
    name = next(r.get("name") for r in data["results"] if r.get("name"))
    for field in next(iter(cols.values())):
        # Histogram of one run's values.
        fig, ax = plt.subplots(figsize=(7, 3.5))
        series = {s: as_numbers(c[field]) for s, c in cols.items()}
        if all(v is not None for v in series.values()):
            lo = min(min(v) for v in series.values())
            hi = max(max(v) for v in series.values())
            bins = min(50, hi - lo + 1) or 1
            for s, v in series.items():
                ax.hist(v, bins=bins, range=(lo, hi + 1), histtype="step", lw=1.5,
                        color=COLORS.get(s), label=s)
            ax.set_xlabel(field)
            ax.set_ylabel("count")
            ax.set_title("%s: %s, %d calls, seed 1" % (name, field, data["n"]))
            ax.legend()
            fig.tight_layout()
            fig.savefig(os.path.join(out, "hist-%s.png" % field), dpi=110)
        plt.close(fig)

        # Distinct values seen as the run goes on.
        fig, ax = plt.subplots(figsize=(7, 3.5))
        for s, c in cols.items():
            seen, ys = set(), []
            for v in c[field]:
                seen.add(v)
                ys.append(len(seen))
            ax.plot(range(1, len(ys) + 1), ys, color=COLORS.get(s), label=s)
        ax.set_xlabel("randomize() calls")
        ax.set_ylabel("distinct %s values" % field)
        ax.set_title("%s: %s" % (name, field))
        ax.legend()
        fig.tight_layout()
        fig.savefig(os.path.join(out, "distinct-%s.png" % field), dpi=110)
        plt.close(fig)
    print("Written: %s/" % out)


def plot_times(dirs, datas):
    names, per = [], {"dvs": [], "smt": []}
    for d, data in zip(dirs, datas):
        summ = data.get("summary", {})
        if not all(s in summ for s in per):
            continue
        names.append(next((r.get("name") for r in data["results"] if r.get("name")), d))
        for s in per:
            per[s].append(summ[s]["ms_per_call"])
    if not names:
        return
    fig, ax = plt.subplots(figsize=(8, 0.5 * len(names) + 1.5))
    y = range(len(names))
    h = 0.38
    for i, s in enumerate(per):
        ax.barh([v + (i - 0.5) * h for v in y], per[s], height=h, color=COLORS[s], label=s)
    ax.set_yticks(list(y))
    ax.set_yticklabels(names)
    ax.invert_yaxis()
    ax.set_xscale("log")
    ax.set_xlabel("solver time per randomize() call (ms, log scale)")
    ax.legend()
    fig.tight_layout()
    fig.savefig("time-per-call.png", dpi=110)
    plt.close(fig)
    print("Written: time-per-call.png")


def main():
    dirs = sys.argv[1:]
    if not dirs:
        sys.exit(__doc__)
    datas = [load(d) for d in dirs]
    for d, data in zip(dirs, datas):
        plot_example(d, data)
    if len(dirs) > 1:
        plot_times(dirs, datas)


if __name__ == "__main__":
    main()
