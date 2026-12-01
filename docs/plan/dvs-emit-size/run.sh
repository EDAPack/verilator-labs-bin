#!/bin/bash
# Verilate each test (with the Verilator in $V) with --solver-dvs and --solver-smt into $S/out/<test>_<solver>
S=${S:-$(dirname $(readlink -f $0))/work}; V=${V:-/packets/edapack/verilator-labs-bin/packages/verilator}
mkdir -p $S; cd $V
ulimit -v 16000000
ls test_regress/t/ | grep -E '^t_(dvs_|randomize|constraint|randcase|std_randomize|rand).*\.v$' | grep -v unsup > $S/tests.txt
mkdir -p $S/out
run1() { t=$1; s=$2; n=${t%.v}
  timeout 120 ./bin/verilator --cc --timing -Wno-fatal --solver-$s -Itest_regress/t --Mdir $S/out/${n}_$s test_regress/t/$t > $S/out/${n}_$s.log 2>&1; echo "$n $s $?"; }
export -f run1; export S
for t in $(cat $S/tests.txt); do echo "$t dvs"; echo "$t smt"; done | xargs -P8 -n2 bash -c 'run1 "$0" "$1"' > $S/rc.txt
