# vivado -mode batch -source vivado/build.tcl -tclargs 16
set root [file dirname [file dirname [file normalize [info script]]]]
set depth 16
if {$argc > 0} {set depth [lindex $argv 0]}
if {$depth ni {16 64 256}} {error "Choose 16, 64 or 256 slots"}

set out [file join $root build nexys_$depth]
file mkdir $out
set part xc7a200tsbg484-1
create_project -in_memory -part $part
foreach name {message_parser order_store order_manager bbo_engine market_top market_demo_controller nexys_video_top} {
    read_verilog -sv [file join $root rtl $name.sv]
}
read_xdc [file join $root recheck nexys_video.xdc]
synth_design -top nexys_video_top -part $part -generic DEPTH=$depth
opt_design
place_design
phys_opt_design
route_design
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out timing.rpt]
report_utilization -hierarchical -file [file join $out utilisation.rpt]
report_route_status -file [file join $out route.rpt]
write_checkpoint -force [file join $out routed.dcp]

foreach type {max min} {
    set path [get_timing_paths -delay_type $type -max_paths 1]
    if {![llength $path]} {error "Missing $type timing path"}
    set slack [get_property SLACK $path]
    puts "Worst $type slack = $slack ns"
    if {$slack < 0} {error "Timing failed at 100 MHz. Check $out/timing.rpt"}
}
write_bitstream -force [file join $out market.bit]
