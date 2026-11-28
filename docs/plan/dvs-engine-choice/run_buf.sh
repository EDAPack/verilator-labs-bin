#!/bin/bash
# Handle path (dvs_handle_new + dvs_randomize, Verilator --solver-dvs's entry) on each
# session's problems, without literal lifting: AUTO routing (dvs_engine_compile) vs forced engines.
S=$(cd $(dirname $0); pwd)
OUT=$S/runs/buf; mkdir -p $OUT
ulimit -v 16000000
for f in $S/sessions/*.smt2; do
  b=$(basename $f .smt2)
  for eng in auto cdcl bitblast; do
    log=$OUT/$b.$eng.log
    [ -s $log ] && continue
    timeout 600 env -u LD_LIBRARY_PATH DVS_ROUTE_LOG=1 BVR_HANDLE_ENGINE=$eng $S/build-diag/bench_vlt_replay $f --reps 3 \
      --passes buffer --no-lift --mode default --calls 210 --warmup 10 --quality > $log 2>&1
    echo "$b $eng rc=$?" >> $OUT/progress.txt
  done
done
echo DONE >> $OUT/progress.txt
