# Baseline and experiments use distinct report folders; default is synthesis only.
# Usage: vivado -mode batch -source fpga_revision/area_optimization/vivado_ooc.tcl -tclargs xc7z020clg400-1 16 8 baseline synth
set root [file normalize [file join [file dirname [info script]] ../..]]
set part xc7z020clg400-1
set engines 16
set blocks 8
set variant baseline
set mode synth
foreach {i name} {0 part 1 engines 2 blocks 3 variant 4 mode} {
    if {$argc > $i} {set $name [lindex $argv $i]}
}
if {$mode ni {synth route}} {error "mode must be synth or route"}
set defs {}
switch -- $variant {
    baseline {}
    heap {set defs {AREA_HEAP}}
    select {set defs {AREA_SELECT}}
    control {set defs {AREA_CTRL}}
    heap-control {set defs {AREA_HEAP AREA_CTRL}}
    combined {set defs {AREA_HEAP AREA_SELECT AREA_CTRL}}
    default {error "Unknown variant: $variant"}
}
set out [file normalize [file join $root fpga_revision area_optimization vivado_reports "${part}_${engines}x${blocks}_${variant}_${mode}"]]
file mkdir $out
set core [file join $root fpga_revision pipelined core.sv]
if {$variant ne "baseline"} {
    # Materialize the defined source in this run directory, avoiding tool-specific
    # macro options. The tracked RTL remains unchanged.
    set src [open [file join $root fpga_revision area_optimization core.sv] r]
    set body [read $src]
    close $src
    set core [file join $out candidate.sv]
    set fd [open $core w]
    foreach d $defs {puts $fd "`define $d"}
    puts $fd $body
    close $fd
}
read_verilog -sv [list [file join $root corrected core.v] $core]
set xdc [file join $out ooc.xdc]
set fd [open $xdc w]
puts $fd {create_clock -name clk -period 10.000 [get_ports clk]}
close $fd
read_xdc $xdc
synth_design -top fpga_pipelined_top -part $part -mode out_of_context -generic "ENGINES=$engines BLOCKS=$blocks"
report_utilization -file [file join $out synth_utilization.rpt]
report_utilization -hierarchical -file [file join $out synth_hierarchy.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out synth_timing.rpt]
write_checkpoint -force [file join $out synth.dcp]
if {$mode eq "synth"} {puts "Synthesis only complete: $out"; exit}
opt_design
set util [report_utilization -return_string]
report_utilization -file [file join $out optimized_utilization.rpt]
# Refuse expensive placement if the post-optimization LUT count exceeds capacity.
if {![regexp {\|\s*Slice LUTs\s*\*?\s*\|\s*([0-9,]+)\s*\|\s*[0-9,]+\s*\|\s*[0-9,]+\s*\|\s*([0-9,]+)} $util -> used avail]} {
    error "Could not read LUT capacity from optimized utilization; inspect report"
}
set used [string map {, ""} $used]
set avail [string map {, ""} $avail]
if {$used > $avail} {error "Area exceeds device capacity: $used / $avail LUTs; synthesis reports retained"}
place_design
report_utilization -file [file join $out placed_utilization.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out placed_timing.rpt]
route_design
report_route_status -file [file join $out route_status.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out routed_timing.rpt]
report_utilization -file [file join $out routed_utilization.rpt]
report_power -file [file join $out estimated_power.rpt]
write_checkpoint -force [file join $out routed.dcp]
