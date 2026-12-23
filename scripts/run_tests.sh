#!/usr/bin/env bash
# Compiles once, then runs all simulations in parallel. Usage: scripts/run_tests.sh
set -u
cd "$(dirname "$0")/.."
VIVADO_BIN=${VIVADO_BIN:-/c/AMDDesignTools/2026.2/Vivado/bin}
mkdir -p build/sim && cp rtl/palette.mem build/sim/ && cd build/sim
"$VIVADO_BIN/xvlog.bat" --sv ../../tb/golden_pkg.sv ../../rtl/{async_fifo,mandel_engine,mandel_renderer,zoom_ctrl,vga_display,mandel_system}.sv ../../tb/tb_*.sv > compile.log 2>&1 || { grep ERROR compile.log; exit 1; }
for t in tb_async_fifo tb_renderer tb_system; do
  "$VIVADO_BIN/xelab.bat" $t -s $t -timescale 1ns/1ps > elab_$t.log 2>&1 || { grep ERROR elab_$t.log; touch elab_failed; } &
done; wait
[ -e elab_failed ] && { rm elab_failed; exit 1; }
run() { local name=$1 snap=$2; shift 2; 
  # Options go through a file: cmd.exe would split "name=value" arguments at the "="
  # Each run gets its own folder, since runs of one snapshot overwrite each other
  rm -rf "run_$name"; mkdir -p "run_$name/xsim.dir"; cp -r xsim.dir/$snap "run_$name/xsim.dir/"
  cp palette.mem "run_$name/"; rm -f $name.log
  ( cd "run_$name"; : > opts; for p in "$@"; do echo "-testplusarg $p" >> opts; done
    "$VIVADO_BIN/xsim.bat" $snap -R -f opts -log ../$name.log > /dev/null 2>&1 ); }
run fifo     tb_async_fifo &
run render   tb_renderer first=0 last=90 stride=15 &
run stalled  tb_renderer first=5 last=80 stride=25 stall=85 &
run system   tb_system &
wait
fail=0
for l in fifo render stalled system; do grep -E '^(PASS|FAIL)' $l.log || { echo "FAIL $l: no result, see build/sim/$l.log"; fail=1; }; done
grep -qE '^FAIL' {fifo,render,stalled,system}.log && fail=1
exit $fail
