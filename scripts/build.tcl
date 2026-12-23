# vivado -mode batch -source scripts/build.tcl     (run from build/fpga)
set root [file normalize [file dirname [info script]]/..]
set_param general.maxThreads 8
read_verilog -sv [glob $root/rtl/*.sv]
read_mem $root/rtl/palette.mem
read_xdc $root/constraints/basys3.xdc
synth_design -top top_basys3 -part xc7a35tcpg236-1
opt_design
place_design
phys_opt_design
route_design
report_timing_summary -file timing.rpt
report_utilization -file utilization.rpt
report_cdc -details -file cdc.rpt
report_drc -file drc.rpt
write_checkpoint -force routed.dcp
write_bitstream -force fractal.bit
puts "RESULT WNS=[get_property SLACK [get_timing_paths -setup]] WHS=[get_property SLACK [get_timing_paths -hold]]"
