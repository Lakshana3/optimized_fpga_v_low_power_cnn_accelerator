# Clock constraints (existing - good)
create_clock -period 10.000 -name clk [get_ports clk]
set_input_jitter clk 0.2
set_clock_uncertainty 0.5 [get_clocks clk]

# Clock buffer placement (good)
set_property HD.CLK_SRC BUFGCTRL_X0Y0 [get_ports clk]

# Input/output delays (good values for 100MHz)
set_input_delay -clock clk 2.0 [get_ports {weight_mask[*]}]
set_input_delay -clock clk 2.0 [get_ports {activations[*]}]
set_output_delay -clock clk 3.0 [get_ports {results[*]}]

# False path for reset (good)
set_false_path -from [get_ports reset] -to [all_registers]

# Recommended additions:
# Group related signals for better optimization
group_path -name weight_path -to [get_ports {weight_mask[*]}]
group_path -name activation_path -to [get_ports {activations[*]}]
group_path -name output_path -from [get_ports {results[*]}]

# Enable aggressive DSP optimization
set_property -name {DSP48E2.DSP_USE_CONSTANT_ROUNDING} -value TRUE -objects [get_cells -hier]
set_property -name {DSP48E2.USE_DPORT} -value TRUE -objects [get_cells -hier]

# Your existing DSP/RAM mapping (good)
set_property -dict {USE_DSP YES} [get_cells -hierarchical -filter {PRIMITIVE_SUBGROUP == dsp}]
set_property -dict {RAM_STYLE block} [get_cells -hierarchical -filter {PRIMITIVE_SUBGROUP == memory}]

# Power optimization (good)
set_property POWER_OPTIMIZED TRUE [current_design]