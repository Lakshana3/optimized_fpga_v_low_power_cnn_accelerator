# Vivado out-of-context resource and timing flow; run from any working directory:
# vivado -mode batch -source fpga_revision/pipelined/vivado_ooc.tcl -tclargs xc7z020clg400-1 16 8
# Target is provisional; adjust part to match the actual FPGA. No board pin mapping.
set root [file normalize [file join [file dirname [info script]] ../..]]
set part xc7z020clg400-1
set engines 16
set blocks 8
if {$argc > 0} {set part [lindex $argv 0]}
if {$argc > 1} {set engines [lindex $argv 1]}
if {$argc > 2} {set blocks [lindex $argv 2]}
set out [file normalize [file join $root fpga_revision pipelined vivado_reports "${part}_${engines}x${blocks}"]]
file mkdir $out
read_verilog -sv [list [file join $root corrected core.v] [file join $root fpga_revision pipelined core.sv]]
# Internal 100 MHz clock constraint; original timing target.
# Boundary I/O delays and reset-release timing depend on host integration,
# and are deliberately not claimed as board-level signoff.
set xdc [file join $out ooc.xdc]
set fd [open $xdc w]
puts $fd {create_clock -name clk -period 10.000 [get_ports clk]}
close $fd
read_xdc $xdc
synth_design -top fpga_pipelined_top -part $part -mode out_of_context -generic "ENGINES=$engines BLOCKS=$blocks"
report_utilization -file [file join $out synth_utilization.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out synth_timing.rpt]
write_checkpoint -force [file join $out synth.dcp]
opt_design
place_design
report_utilization -file [file join $out placed_utilization.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out placed_timing.rpt]
route_design
report_route_status -file [file join $out route_status.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out routed_timing.rpt]
report_utilization -file [file join $out routed_utilization.rpt]
report_power -file [file join $out estimated_power.rpt]
write_checkpoint -force [file join $out routed.dcp]
