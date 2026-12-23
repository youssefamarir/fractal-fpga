#!/usr/bin/env bash
# Simulates the RTL over the zoom sequence (every pixel still checked against the
# reference model) and assembles docs/zoom.gif. Usage: scripts/render_zoom.sh [jobs]
set -u
cd "$(dirname "$0")/.."
VIVADO_BIN=${VIVADO_BIN:-/c/AMDDesignTools/2026.2/Vivado/bin}
JOBS=${1:-6}
mkdir -p build/zoom && cd build/zoom && rm -f f_*.txt r_*.log
"$VIVADO_BIN/xvlog.bat" --sv ../../tb/golden_pkg.sv ../../rtl/{mandel_engine,mandel_renderer}.sv ../../tb/tb_renderer.sv > compile.log 2>&1 || exit 1
printf -- "-generic_top H=320\n-generic_top V=240\n" > elab.opt   # cmd.exe would split "H=320"
"$VIVADO_BIN/xelab.bat" tb_renderer -s zoom -f elab.opt > elab.log 2>&1 || { grep ERROR elab.log; exit 1; }
for ((j = 0; j < JOBS; j++)); do
  ( rm -rf d$j; mkdir -p d$j/xsim.dir; cp -r xsim.dir/zoom d$j/xsim.dir/; cd d$j
    printf -- '-testplusarg %s\n' first=$((2*j)) last=100 stride=$((2*JOBS)) dump=../f_ > opts
    "$VIVADO_BIN/xsim.bat" zoom -R -f opts -log ../r_$j.log > /dev/null 2>&1 ) &
done; wait
grep -hE '^(PASS|FAIL)' r_*.log
[ "$(grep -lE '^PASS' r_*.log | wc -l)" = "$JOBS" ] || exit 1
cd ../.. && py scripts/images.py gif rtl/palette.mem docs/zoom.gif 320 240 build/zoom/f_*.txt && ls -l docs/zoom.gif
