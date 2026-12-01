#!/bin/bash
# C++-compile each verilated model in $S/out (model classes only, -j1 per model, 8 models at once).
# Writes "<dir> <rc> <user+sys seconds>" lines to $S/compile.txt.
S=${S:-$(dirname $(readlink -f $0))/work}; V=${V:-/packets/edapack/verilator-labs-bin/packages/verilator}
ulimit -v 16000000
export S VERILATOR_ROOT=$V
c1() { d=$1; mk=$(ls $d/V*.mk | grep -v '_classes\|_ver' | head -1); top=$(basename $mk .mk)
  /usr/bin/time -f "%U %S" -o $d/compile.time make -C $d -f $top.mk ${top}__ALL.a > $d/compile.log 2>&1; rc=$?
  echo "$(basename $d) $rc $(awk '{print $1+$2}' $d/compile.time)"; }
export -f c1
awk '$3==0 {print $1"_"$2}' $S/rc.txt | sed "s|^|$S/out/|" | xargs -P8 -n1 bash -c 'c1 "$0"' > $S/compile.txt
