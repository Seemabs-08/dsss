#========================================================
# DSSS BASIC - TIMING CONSTRAINTS
#========================================================

#--------------------------------------------------------
# 1. CLOCK PERIOD (CHANGE ONLY THIS VALUE)
#--------------------------------------------------------

set CLK_PERIOD 15.000

#--------------------------------------------------------
# 2. CLOCK DEFINITION
#--------------------------------------------------------

create_clock -name CLK \
    -period $CLK_PERIOD \
    [get_ports clk]

#--------------------------------------------------------
# 3. CLOCK UNCERTAINTY - 20%
#--------------------------------------------------------

set CLK_UNCERTAINTY [expr {$CLK_PERIOD * 0.20}]

set_clock_uncertainty -setup $CLK_UNCERTAINTY [get_clocks CLK]
set_clock_uncertainty -hold  0.050  [get_clocks CLK]

#--------------------------------------------------------
# 4. INPUT DELAY - 5%
#--------------------------------------------------------

set INPUT_DELAY [expr {$CLK_PERIOD * 0.05}]

set_input_delay -clock CLK -max $INPUT_DELAY \
    [remove_from_collection [all_inputs] [get_ports clk]]

set_input_delay -clock CLK -min 0.0 \
    [remove_from_collection [all_inputs] [get_ports clk]]

#--------------------------------------------------------
# 5. OUTPUT DELAY - 5%
#--------------------------------------------------------

set OUTPUT_DELAY [expr {$CLK_PERIOD * 0.05}]

set_output_delay -clock CLK -max $OUTPUT_DELAY \
    [all_outputs]

set_output_delay -clock CLK -min 0.0 \
    [all_outputs]

#--------------------------------------------------------

# 6. MAXIMUM TRANSITION

#--------------------------------------------------------

set MAX_TRANSITION 0.150

#set_max_transition $MAX_TRANSITION [current_design]

#--------------------------------------------------------

# 7. OUTPUT LOAD

#--------------------------------------------------------

set OUTPUT_LOAD 0.020

set_load $OUTPUT_LOAD [all_outputs]

#========================================================
# END OF SDC
#========================================================

