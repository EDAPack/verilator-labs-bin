#!/bin/bash
# Serial replay of every simbench session, default routing vs --engine cdcl.
S=$(cd $(dirname $0); pwd)
OUT=$S/runs/all; mkdir -p $OUT
ulimit -v 16000000
for f in $S/sessions/*.smt2; do
  b=$(basename $f .smt2)
  for eng in auto cdcl; do
    log=$OUT/$b.$eng.log
    [ -s $log ] && continue
    timeout 900 env -u LD_LIBRARY_PATH $S/build/bench_vlt_replay $f --reps 5 --passes api-cache \
      --mode default --calls 210 --warmup 10 --quality --engine $eng > $log 2>&1
    echo "$b $eng rc=$?" >> $OUT/progress.txt
  done
done
echo DONE >> $OUT/progress.txt
