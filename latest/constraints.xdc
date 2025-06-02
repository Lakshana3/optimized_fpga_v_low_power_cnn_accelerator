# Clock constraints (existing - good)
create_clock -period 10.000 -name clk [get_ports clk]
set_input_jitter clk 0.2
set_clock_uncertainty 0.5 [get_clocks clk]

# Clock buffer placement (good)
set_property HD.CLK_SRC BUFGCTRL_X0Y0 [get_ports clk]
set_property PACKAGE_PIN AE5 [get_ports clk]
set_property IOSTANDARD LVCMOS18 [get_ports clk]

# Input/output delays (good values for 100MHz)
set_input_delay -clock clk 2.0 [get_ports {weight_mask[*]}]
set_input_delay -clock clk 2.0 [get_ports {activations[*]}]
set_output_delay -clock clk 3.0 [get_ports {results[*]}]

# False path for reset (good)
set_false_path -from [get_ports reset] -to [all_registers]

# Recommended additions:
# Group related signals for better optimization
# Path groups
group_path -name weight_path -to [get_ports {weight_mask[*]}]
group_path -name activation_path -to [get_ports {activations[*]}]
group_path -name output_path -from [get_ports {results[*]}]

# Enable aggressive DSP optimization
set_property -name {DSP48E2.DSP_USE_CONSTANT_ROUNDING} -value TRUE -objects [get_cells -hier]
set_property -name {DSP48E2.USE_DPORT} -value TRUE -objects [get_cells -hier]
# Your existing DSP/RAM mapping (good)
set_property -dict {USE_DSP YES} [get_cells -hierarchical -filter {PRIMITIVE_SUBGROUP == dsp}]

# Timing constraints
set_max_delay 8 -from [get_pins -hierarchical */booth_encoded*] -to [get_pins -hierarchical */full_result*]
set_multicycle_path 4 -setup -through [get_pins -hierarchical */sum_stage*]
set_multicycle_path 3 -hold -through [get_pins -hierarchical */sum_stage*]
set_property CLOCK_TO_Q 0.5 [get_cells -hierarchical -filter {PRIMITIVE_TYPE =~ REGISTER.*}]
set_multicycle_path 2 -setup -through [get_pins -hierarchical */accum_stage1*]
set_multicycle_path 1 -hold -through [get_pins -hierarchical */accum_stage1*]

# Power optimization (good)
set_property POWER_OPTIMIZED TRUE [current_design]
set_power_opt -clock_networks true
set_power_opt -leakage true
set_power_opt -dynamic true

# Memory mapping
set_property -dict {RAM_STYLE block} [get_cells -hierarchical -filter {PRIMITIVE_SUBGROUP == memory}]