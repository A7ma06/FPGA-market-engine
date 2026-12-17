# Open a fresh Vivado session and choose Tools > Run Tcl Script > build150.tcl.
set here [file dirname [file normalize [info script]]]
set root [file dirname [file dirname $here]]
source [file join $here timing.tcl]
set out [file join $root build run_[clock format [clock seconds] -format %Y%m%d_%H%M%S]]
if {[file exists $out]} {error "Existing run directory: $out"}
file mkdir $out
puts "NAS150 build: $out"
create_project nas150 $out -part xc7a200tsbg484-1
foreach name {message_parser order_store order_manager bbo_engine market_top replay48} {
    add_files -norecurse [file join $root hw rtl $name.sv]
}
add_files -norecurse [file join $here capture150_top.sv]
add_files -fileset constrs_1 [file join $here nexys_video.xdc]
create_ip -name ila -vendor xilinx.com -library ip -module_name market_ila
set ip [get_ips market_ila]
set_property CONFIG.C_NUM_OF_PROBES 5 $ip
set_property -dict [list CONFIG.C_DATA_DEPTH 2048 CONFIG.C_INPUT_PIPE_STAGES 2 \
    CONFIG.C_PROBE0_WIDTH 1 CONFIG.C_PROBE1_WIDTH 1 CONFIG.C_PROBE2_WIDTH 32 \
    CONFIG.C_PROBE3_WIDTH 32 CONFIG.C_PROBE4_WIDTH 140] $ip
if {[get_property CONFIG.C_NUM_OF_PROBES $ip] != 5} {error "Expected five probes"}
generate_target all $ip
set_property top capture150_top [current_fileset]
update_compile_order -fileset sources_1
set_property strategy Performance_Explore [get_runs impl_1]
launch_runs impl_1 -to_step route_design -jobs 4
wait_on_run impl_1
set status [get_property STATUS [get_runs impl_1]]
if {![string match -nocase "*route_design complete*" $status]} {
    error "Implementation stopped ($status). See the first ERROR in Messages."
}
open_run impl_1
set reports [file join $out evidence]
file mkdir $reports
report_clocks -file [file join $reports clocks.rpt]
report_route_status -file [file join $reports route.rpt]
report_utilization -hierarchical -file [file join $reports utilisation.rpt]
report_timing -delay_type max -max_paths 10 -file [file join $reports setup.rpt]
report_timing -delay_type min -max_paths 10 -file [file join $reports hold.rpt]
check_timing -verbose -file [file join $reports constraints.rpt]
report_drc -file [file join $reports drc.rpt]
report_cdc -file [file join $reports cdc.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $reports timing.rpt]

# Check a timed register path inside the actual engine, independently of the ILA.
set engine_pins [get_pins -hier -filter {NAME =~ *engine/*/C && REF_PIN_NAME == C}]
if {![llength $engine_pins]} {error "Review engine hierarchy in utilisation.rpt"}
set engine_clock [get_clocks -of_objects $engine_pins]
if {[llength $engine_clock] != 1} {error "Expected one clock driving engine registers"}
set period [get_property PERIOD $engine_clock]
if {abs($period - 1000.0/150) > 0.002} {error "Unexpected engine period: $period ns"}
set engine_regs [get_cells -of_objects $engine_pins]
if {![llength [get_timing_paths -from $engine_regs -to $engine_regs -max_paths 1]]} {
    error "Missing internal engine setup path"
}
report_timing -from $engine_regs -to $engine_regs -max_paths 1 -file [file join $reports engine.rpt]
lassign [timing_slacks [file join $reports timing.rpt]] setup hold pulse
puts "Engine: [get_property NAME $engine_clock] at $period ns. WNS $setup WHS $hold WPWS $pulse"
puts "Reports: $reports"
if {$setup < 0 || $hold < 0 || $pulse < 0} {error "Timing failed. Send the evidence folder before programming."}
write_debug_probes -force [file join $out nas150.ltx]
write_bitstream -force [file join $out nas150.bit]
puts "NAS150 READY. Review reports, then use nas150.bit and nas150.ltx from $out"
