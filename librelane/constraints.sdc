# =============================================================================
# Silicon Dreams · Module 3 · constraints.sdc
# =============================================================================

# Primary clock
create_clock -name clk_ext -period 10.0 [get_ports clk]

# Try to create generated clock - fail silently if pin not found
set gclk_pin [get_pins -quiet u_axiom_gate/u_icg/GCLK]
if { [llength $gclk_pin] > 0 } {
    create_generated_clock -name gclk_axiom \
        -source [get_ports clk] \
        -divide_by 1 \
        -add \
        $gclk_pin
    
    # CRITICAL: Physically exclusive clock groups
    # This prevents STA from analyzing paths that can never occur
    set_clock_groups -physically_exclusive \
        -group {clk_ext} \
        -group {gclk_axiom}
    
    puts "INFO: Generated clock gclk_axiom created successfully"
    puts "INFO: Physically exclusive clock groups set"
} else {
    puts "WARNING: gclk pin not found - skipping clock groups"
    puts "INFO: This is expected during initial RTL simulation"
}

# Input/Output delays
set_input_delay  -clock clk_ext -max 2.0 [get_ports {ui_in[*] uio_in[*] ena rst_n}]
set_output_delay -clock clk_ext -max 2.0 [get_ports {uo_out[*] uio_out[*] uio_oe[*]}]

# False paths on reset
set_false_path -from [get_ports rst_n] -to [get_pins */sync_ff1/D]

# Max transition and capacitance
set_max_transition 0.75 [current_design]
set_max_capacitance 0.2 [current_design]
