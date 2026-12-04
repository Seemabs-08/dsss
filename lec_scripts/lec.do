# Run from the repository root in Conformal Tcl mode.
# Set lib_file, lec_run and the matching report directory before launching Conformal.
foreach name {lib_file lec_run} {
    if {![info exists ::env($name)] || [string trim $::env($name)] eq ""} {
        error "Export $name before launching Conformal."
    }
}

set libraries $::env(lib_file)
set golden [file normalize rtl/dsss_32_controller.v]
switch -- $::env(lec_run) {
    baseline  {set report_var BASELINE_REPORT_DIR}
    optimised {set report_var OPTIMISED_REPORT_DIR}
    default   {error "lec_run must be baseline or optimised."}
}
if {![info exists ::env($report_var)] || [string trim $::env($report_var)] eq ""} {
    error "Set $report_var from the matching synthesis report_dir.txt."
}
set revised [file normalize [file join $::env($report_var) dsss_32_controller_mapped.v]]
foreach input_file [concat $libraries [list $golden $revised]] {
    if {![file isfile $input_file] || ![file readable $input_file]} {
        error "Cannot read $input_file."
    }
}
if {$golden eq $revised} {
    error "The revised netlist must be distinct from the golden RTL."
}

set report_dir [file join [file dirname $revised] lec_[clock seconds]_[pid]]
file mkdir $report_dir

vpx set log file [file join $report_dir lec_synthesis.log] -replace
vpx set system mode setup
vpx read library {*}$libraries -liberty -both
vpx read design $golden -verilog -golden
vpx read design $revised -verilog -revised
vpx set root module dsss_32_controller -both

vpx report design data
vpx report black box

vpx set flatten model -seq_constant_x_to 0
vpx set flatten model -nodff_to_dlat_zero
vpx set flatten model -nodff_to_dlat_feedback
vpx set flatten model -hier_seq_merge
vpx set flatten model -gated_clock

vpx set system mode lec
vpx add compare points -all
vpx compare

vpx report verification > [file join $report_dir lec_verification.rpt]
vpx report statistics > [file join $report_dir lec_statistics.rpt]
vpx report unmapped points > [file join $report_dir lec_unmapped_points.rpt]
vpx report compare data > [file join $report_dir lec_compare_data.rpt]
vpx report messages > [file join $report_dir lec_messages.rpt]
puts "Review equivalence results and black boxes before accepting this run: $report_dir"
