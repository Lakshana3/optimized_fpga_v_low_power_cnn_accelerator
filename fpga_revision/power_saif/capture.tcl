# XSim Tcl script. Warm the netlist before logging; no reset transient.
run 1169 ns
current_scope /tb_power/dut
set signals [get_objects -r *]
if {[llength $signals] == 0} {error "No DUT signals found for SAIF"}
puts "SAIF: logging [llength $signals] HDL objects"
open_saif workload.saif
log_saif $signals
run 7680 ns
close_saif
# The final slot ends at 8850 ns and the scoreboard writes its PASS file.
run 20 ns
quit
