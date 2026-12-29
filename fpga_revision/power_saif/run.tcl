# Run from Vivado 2024.2: vivado -mode batch -source fpga_revision/power_saif/run.tcl -tclargs heap
set script_dir [file normalize [file dirname [info script]]]
set root [file normalize [file join $script_dir ../..]]
if {$argc < 1 || $argc > 2} {error "Usage: -tclargs heap|heap-local ?routed.dcp?"}
set variant [lindex $argv 0]
switch -- $variant {
    heap {set folder area_optimization}
    heap-local {set folder area_followup}
    default {error "Expected heap or heap-local"}
}
set dcp [file join $root fpga_revision $folder vivado_reports "xc7z020clg400-1_16x8_${variant}_route" routed.dcp]
if {$argc == 2} {set dcp [file normalize [lindex $argv 1]]}
if {![file isfile $dcp]} {error "Missing routed checkpoint: $dcp. Supply its full path as the second argument."}
# New directory for each experiment: never overwrite previous results/checkpoints.
set out [file join $script_dir runs "${variant}_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"]
if {[file exists $out]} {error "Output directory exists: $out"}
file mkdir $out
puts "Results directory: $out"
open_checkpoint $dcp
if {[get_property PART [current_design]] ne "xc7z020clg400-1"} {error "Wrong target part"}
if {[llength [get_ports -quiet {weight_mask[*]}]] != 640 ||
    [llength [get_ports -quiet {activations[*]}]] != 512 ||
    [llength [get_ports -quiet {results[*]}]] != 2304} {
    error "Expected full 16x8 design"
}
set clock_obj [get_clocks -quiet clk]
if {[llength $clock_obj] != 1 || abs([get_property PERIOD $clock_obj]-10.0)>0.001} {
    error "Expected one 10 ns clk constraint"
}
# Preserve settings and get the vectorless report from the same checkpoint.
report_power -file [file join $out power_vectorless.rpt]
write_verilog -mode funcsim [file join $out routed_funcsim.v]

# Use the installed simulator from the same Vivado release.
if {![info exists ::env(XILINX_VIVADO)]} {error "XILINX_VIVADO not set. Run from Vivado."}
set install [file normalize $::env(XILINX_VIVADO)]
set glbl [file join $install data verilog src glbl.v]
if {![file isfile $glbl]} {error "glbl.v missing: $glbl"}
proc run_tool {name args} {
    global install
    set exe [file join $install bin $name]
    if {$::tcl_platform(platform) eq "windows"} {append exe .bat}
    if {![file exists $exe]} {
        set exe [auto_execok $name]
        if {$exe eq ""} {error "Cannot find $name"}
    }
    set log [file join [pwd] "${name}_console.log"]
    puts "Running $name; log: $log"
    if {[catch {exec {*}$exe {*}$args > $log 2>@1} msg]} {
        error "$name failed: $msg. Inspect $log"
    }
}
cd $out
run_tool xvlog --sv [file join $script_dir tb_power.sv]
run_tool xvlog routed_funcsim.v $glbl
run_tool xelab -debug typical -L unisims_ver -L unimacro_ver -L secureip tb_power glbl -s power_snapshot
run_tool xsim power_snapshot -tclbatch [file join $script_dir capture.tcl]
if {![file isfile workload_summary.txt]} {error "Simulation did not complete the functional checks"}
set f [open workload_summary.txt r]
set summary [read $f]
close $f
if {![string match "PASS:*" $summary]} {error "Workload did not pass"}
if {![file isfile workload.saif] || [file size workload.saif] == 0} {error "SAIF missing or empty"}
# Annotate the original routed netlist, never re-synthesize or reroute.
read_saif -strip_path tb_power/dut -out_file saif_mapping.rpt workload.saif
report_power -file power_activity.rpt
puts "Completed: $out"
puts $summary
