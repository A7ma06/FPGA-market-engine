# Dedicated 100 MHz diagnostic build. CPU RESET restarts the replay without stopping the ILA clock.
set root [file dirname [file dirname [file normalize [info script]]]]
foreach file {rtl/nexys_video_top.sv recheck/nexys_video.xdc} {
    if {![file isfile [file join $root $file]]} {
        error "Extract the full archive first. Missing $root/$file"
    }
}
set out [file join $root build basic5_[clock format [clock seconds] -format %Y%m%d_%H%M%S]]
if {[file exists $out]} {error "Capture directory already exists"}
file mkdir $out
puts "NAS-Eng1ne | 5 ILA probes | 100 MHz | $out"
create_project basic5 $out -part xc7a200tsbg484-1
foreach name {message_parser order_store order_manager bbo_engine market_top market_demo_controller} {
    add_files -norecurse [file join $root rtl $name.sv]
}
set f [open [file join $root rtl nexys_video_top.sv]]
set src [read $f]
close $f
set probes {
    // Keep the trigger, completion and both prices individually visible.
    wire accept_event = in_valid && in_ready;
    wire [70:0] event_detail = {
        in_data[127:126], in_data[117:86], in_data[53:22],
        test_fail, test_pass, best_ask_valid, best_bid_valid, error
    };
    market_ila trace (
        .clk(clk),
        .probe0(accept_event),
        .probe1(done),
        .probe2(best_bid),
        .probe3(best_ask),
        .probe4(event_detail)
    );
}
if {[regsub {endmodule\s*$} $src {} src] != 1} {error "Cannot insert ILA"}
append src $probes "\nendmodule\n"
set board [file join $out trace_top.sv]
set f [open $board w]
puts $f $src
close $f
add_files -norecurse $board
add_files -fileset constrs_1 [file join $root recheck nexys_video.xdc]
create_ip -name ila -vendor xilinx.com -library ip -module_name market_ila
set ip [get_ips market_ila]
set_property CONFIG.C_NUM_OF_PROBES 5 $ip
set_property -dict [list CONFIG.C_DATA_DEPTH 1024 CONFIG.C_PROBE0_WIDTH 1 CONFIG.C_PROBE1_WIDTH 1 CONFIG.C_PROBE2_WIDTH 32 CONFIG.C_PROBE3_WIDTH 32 CONFIG.C_PROBE4_WIDTH 71] $ip
if {[get_property CONFIG.C_NUM_OF_PROBES $ip] != 5} {
    error "ILA probe count mismatch. Check the market_ila configuration."
}
generate_target all $ip
set_property top nexys_video_top [current_fileset]
update_compile_order -fileset sources_1
launch_runs impl_1 -to_step route_design -jobs 4
wait_on_run impl_1
if {[string match -nocase *error* [get_property STATUS [get_runs impl_1]]]} {
    error "Implementation did not finish. See the first error in Messages and $out/basic5.runs."
}
open_run impl_1
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $out timing.rpt]
report_route_status -file [file join $out route.rpt]
proc capture_slacks {timing} {
    set f [open $timing r]
    set report [read $f]
    close $f
    set header 0
    foreach line [split $report "\n"] {
        if {[regexp {WNS\(ns\).*WHS\(ns\).*WPWS\(ns\)} $line]} {
            set header 1
            continue
        }
        if {!$header || ![regexp {^\s*[-+]?[0-9]} $line]} {continue}
        set columns [regexp -all -inline {\S+} $line]
        set slacks {}
        foreach index {0 4 8} {
            set slack [lindex $columns $index]
            if {![regexp {^[+-]?[0-9]+(\.[0-9]+)?$} $slack]} {
                error "Cannot read timing slacks from $timing"
            }
            lappend slacks $slack
        }
        return $slacks
    }
    error "Missing design timing summary in $timing"
}

foreach slack [capture_slacks [file join $out timing.rpt]] {
    if {$slack < 0} {error "Timing failed. Check timing.rpt."}
}
write_debug_probes -force [file join $out capture.ltx]
write_bitstream -force [file join $out capture.bit]
puts "Review timing.rpt and route.rpt in $out. Use capture.bit with capture.ltx."
