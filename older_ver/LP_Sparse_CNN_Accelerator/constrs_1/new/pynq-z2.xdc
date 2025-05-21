## Clock (100MHz)
create_clock -period 10.000 -name clk [get_ports clk]
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets clk]  # Needed for simulation

## Reset (Active-low)
set_property -dict {
    PACKAGE_PIN D19 
    IOSTANDARD LVCMOS33 
    PULLUP true  # Important for simulation
} [get_ports reset_n]

## Ready LED
set_property -dict {
    PACKAGE_PIN R14
    IOSTANDARD LVCMOS33
    DRIVE 8
    SLEW SLOW
} [get_ports ready]

## Simulation-specific settings
set_property XSIM.SIMULATE_LOG_ALL_SIGNALS true [current_fileset]