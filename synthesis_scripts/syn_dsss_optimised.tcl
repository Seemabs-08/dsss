###############################################################################
# Design Name:      dsss_32_controller
# Project Name:     IEEE 802.15.4 DSSS Baseband Controller
#
# Description:      Synthesizable Verilog-2001 32-chip direct-sequence spread
#                   spectrum (DSSS) transmitter and receiver controller.
#                   Performs chip-level code mapping, sliding correlator match,
#                   and configurable threshold detection.
#
# Owner:            Seema B S
# Authors:          Seema B S, Dr. Narendra C P, Chandra Mohan U
# Organization:     Bangalore Institute of Technology
# Collaboration :   In Collaboration with Banashree Semiconductors
###############################################################################

# 1. DESIGN CONFIGURATION
set top "dsss_32_controller"

if {![info exists ::env(lib_file)] || [string trim $::env(lib_file)] eq ""} {
    error "Export lib_file as a Tcl list of Liberty file paths before starting Genus."
}
set lib_file $::env(lib_file)
foreach library $lib_file {
    if {![file isfile $library] || ![file readable $library]} {
        error "Cannot read Liberty file: $library"
    }
}

set rtl_filelist "rtl/dsss_32_controller.v"

set sdc_file "sdc/dsss_32_controller.sdc"
foreach input_file [list $rtl_filelist $sdc_file] {
    if {![file isfile $input_file] || ![file readable $input_file]} {
        error "Cannot read $input_file. Run Genus from the repository root."
    }
}

#==============================================================================
# 2. CREATE SINGLE OUTPUT DIRECTORY
#==============================================================================

set run_stamp [clock format [clock seconds] -format "%Y%m%d_%H%M%S"]

set report_dir "./dsss_32_controller/optimised/run_${run_stamp}_[pid]"

file mkdir $report_dir

puts "=================================================="
puts " Design       : $top"
puts " Output folder: $report_dir"
puts "=================================================="

#==============================================================================
# 3. LIBRARY AND RTL SETUP
#==============================================================================

#set_db init_hdl_search_path $rtl_dir

read_libs $lib_file

read_hdl -sv $rtl_filelist

elaborate $top

#==============================================================================
# 4. APPLY TIMING CONSTRAINTS
#==============================================================================

read_sdc $sdc_file


define_cost_group -name Reg2Reg -design [current_design]
path_group -from [get_db insts * -if {.is_flop == true}] -to [get_db insts * -if {.is_flop == true}] -name Reg2Reg -group Reg2Reg
# Keep a copy of the input constraints.
file copy -force $sdc_file "${report_dir}/constraints.sdc"

#==============================================================================
# 5. PRE-SYNTHESIS CHECKS
#==============================================================================

if {[catch {
    check_design -all > "${report_dir}/check_design_elaborate.rpt"
} msg]} {
    puts "INFO: check_design: $msg"
}

if {[catch {
    report_timing -lint > "${report_dir}/00_timing_lint_pre.rpt"
} msg]} {
    puts "INFO: Pre-synthesis timing lint: $msg"
}

set_db auto_ungroup none
#set_db delete_unloaded_seqs false
#set_db optimize_constant_0_flops false
#set_db optimize_constant_1_flops false
#set_db hdl_preserve_unused_registers true

#==============================================================================
# 6. SYNTHESIS
#==============================================================================

set_db syn_generic_effort high
set_db syn_map_effort high
set_db syn_opt_effort high

syn_generic


set_db tns_opto true; #enable total negative slack optimization
set_db common_ui false
set_attr pbs_extreme_map true; # enable timing optimization
set_attr ultra_global_mapping true; #enable timing optimization
set_attr common_ui true

syn_map

syn_opt

puts "Synthesis completed. Generating reports..."

if {[catch {
    check_design -all > "${report_dir}/check_design_opt.rpt"
} msg]} {
    puts "INFO: check_design: $msg"
}

#==============================================================================
# 7. AREA REPORTS
#==============================================================================

if {[catch {
    report_area > "${report_dir}/01_area.rpt"
} msg]} {
    puts "WARNING: Area report: $msg"
}

if {[catch {
    report_area -summary > "${report_dir}/02_area_hierarchical.rpt"
} msg]} {
    puts "INFO: Hierarchical area report: $msg"
}

#==============================================================================
# 8. TIMING REPORTS
#==============================================================================

if {[catch {
    report_timing -max_paths 100 \
        > "${report_dir}/03_timing_setup.rpt"
} msg]} {
    puts "WARNING: Setup timing report: $msg"
}

if {[catch {
    report_timing -early -nworst 20 \
        > "${report_dir}/04_timing_hold.rpt"
} msg]} {
    puts "INFO: Hold timing report: $msg"
}

if {[catch {
    report_design_rules \
        > "${report_dir}/06_design_rules.rpt"
} msg]} {
    puts "INFO: Design-rule report: $msg"
}

#==============================================================================
# 9. QUALITY OF RESULTS
#==============================================================================

if {[catch {
    report_qor > "${report_dir}/07_qor.rpt"
} msg]} {
    puts "WARNING: QoR report: $msg"
}

#==============================================================================
# 10. STANDARD-CELL / GATE STATISTICS
#==============================================================================

if {[catch {
    report_gates > "${report_dir}/08_gate_statistics.rpt"
} msg]} {
    puts "INFO: Gate statistics: $msg"
}

#==============================================================================
# 11. POWER REPORT
#==============================================================================

if {[catch {
    report_power > "${report_dir}/09_power.rpt"
} msg]} {
    puts "INFO: Power report: $msg"
}

# This script does not annotate simulation activity. Import and verify the
# waveform in a separate power-analysis flow for activity-based estimates.

#==============================================================================
# 12. CLOCKS, UNITS AND LOGIC DEPTH
#==============================================================================

if {[catch {
    report_clock > "${report_dir}/10_clocks.rpt"
} msg]} {
    puts "INFO: Clock report: $msg"
}

if {[catch {
    report_units > "${report_dir}/11_units.rpt"
} msg]} {
    puts "INFO: Unit report: $msg"
}

if {[catch {
    report_logic_levels_histogram \
        > "${report_dir}/12_critical_paths_logic_depth.rpt"
} msg]} {
    puts "INFO: Critical-path report: $msg"
}

#==============================================================================
# 13. WRITE MAPPED VERILOG NETLIST
#==============================================================================

write_hdl > "${report_dir}/${top}_mapped.v"

#==============================================================================
# 14. WRITE SYNTHESIS DATABASE
#==============================================================================

# Save the post-synthesis design database for later restoration.
if {[catch {
    write_db "${report_dir}/${top}_synth.db"
} msg]} {
    puts "WARNING: write_db failed. Check your Genus version and syntax: $msg"
}

# Save the effective constraints, if supported by this release.
if {[catch {
    write_sdc > "${report_dir}/${top}_mapped.sdc"
} msg]} {
    puts "INFO: SDC export: $msg"
}

set rpt_file [open "${report_dir}/total_nets_count.rpt" w]

# Get the length of the nets database list and write it
puts $rpt_file [llength [get_db nets]]

# Close the file safely
close $rpt_file
#==============================================================================
# 15. FINAL STATUS
#==============================================================================

puts "=================================================="
puts " Synthesis flow finished"
puts " Design       : $top"
puts " Reports      : $report_dir"
puts " Netlist      : ${report_dir}/${top}_mapped.v"
puts " Database     : ${report_dir}/${top}_synth.db"
puts " Constraints  : ${report_dir}/${top}_mapped.sdc"
puts "=================================================="
###############################################################################

# Publish the latest completed run directory for the parent shell to load.
set handoff_file [file join [file dirname $report_dir] report_dir.txt]
set handoff_tmp "${handoff_file}.[pid].tmp"
set handoff_channel [open $handoff_tmp w]
puts $handoff_channel [file normalize $report_dir]
close $handoff_channel
file rename -force $handoff_tmp $handoff_file
puts " LEC handoff  : $handoff_file"
