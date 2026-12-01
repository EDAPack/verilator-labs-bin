#!/bin/sh
# Bundle what a dv-solve issue report needs into bug-report-<example>-<date>.tar.gz:
#   - versions: verilator --version, the solver lines of verilator -V, OS
#   - the example's sources (*.sv, *.svh, Makefile, README.md)
#   - for each back-end: the build log, the run log, the solver statistics,
#     and a log of every solve (+verilator+solver+file+), for one seed
#   - out/compare.md, if `make compare` has been run
#   - REPORT.md: the fields the issue forms ask for, partly filled in
#
# Usage (from an example's Makefile: make bug-report SEED=<n> N=<calls>):
#   bug_report.sh DIR
# Environment: VERILATOR (default verilator), SEED (default 1), N (default 100).
# Attach the .tar.gz to an issue at https://github.com/edapack/verilator-labs-bin/issues

set -u
DIR=$(cd "${1:-.}" && pwd)
VERILATOR=${VERILATOR:-verilator}
SEED=${SEED:-1}
N=${N:-100}
NAME=$(basename "$DIR")
STAMP=$(date +%Y%m%d-%H%M%S)
WORK=$(mktemp -d)
B="$WORK/bug-report-$NAME"
mkdir -p "$B/src"

cd "$DIR" || exit 1
for f in *.sv *.svh Makefile README.md; do
    [ -f "$f" ] && cp "$f" "$B/src/"
done
[ -f out/compare.md ] && cp out/compare.md "$B/"

{
    echo "\$ $VERILATOR --version"
    $VERILATOR --version 2>&1
    echo "\$ $VERILATOR -V | grep -i solver"
    $VERILATOR -V 2>&1 | grep -i -E 'solver|dv_solve'
    echo "\$ uname -a"
    uname -a
} > "$B/versions.txt"

for s in dvs smt; do
    echo "bug-report: $s back-end, seed $SEED, $N calls" >&2
    mkdir -p "$B/$s"
    make --no-print-directory SOLVER=$s VERILATOR="$VERILATOR" SEED=$SEED N=$N log \
        > "$B/$s/make.log" 2>&1
    echo "exit status $?" >> "$B/$s/make.log"
    for f in build.log run-s$SEED.log stats-s$SEED.txt solver-s$SEED.log; do
        [ -f "out/$s/$f" ] && cp "out/$s/$f" "$B/$s/"
    done
done

summary() {  # <solver>
    grep -h '^EXAMPLE' "$B/$1/run-s$SEED.log" 2>/dev/null \
        || grep -h -m1 '^%Error' "$B/$1/build.log" 2>/dev/null \
        || echo "did not run; see $1/make.log"
}

cat > "$B/REPORT.md" <<EOF
# dv-solve report: $NAME

Fill in the blanks, then paste this into an issue form at
https://github.com/edapack/verilator-labs-bin/issues and attach the .tar.gz.

- Verilator version: $($VERILATOR --version 2>&1 | head -1)
- Platform: $(uname -sm)
- Seed: +verilator+seed+$SEED, $N calls
- dvs result: $(summary dvs)
- smt result: $(summary smt)
- What happens (compile error / wrong value / unsat / crash / slow / poor spread):
- What you expected:

Files: versions.txt; src/ (the testcase); dvs/ and smt/ (build log, run log,
solver statistics, solver log); compare.md if present.
EOF

TAR="$DIR/bug-report-$NAME-$STAMP.tar.gz"
tar -C "$WORK" -czf "$TAR" "bug-report-$NAME"
rm -rf "$WORK"
echo "Written: $TAR"
echo "Fill in REPORT.md inside it (or copy its fields into the issue form) and attach it."
