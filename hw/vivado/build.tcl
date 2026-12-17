# Run in a fresh Vivado session. Leaves the routed design open for inspection.
set here [file dirname [file normalize [info script]]]
set root [file dirname [file dirname $here]]
source [file join $here timing.tcl]
set targets {150}
set depth 16
if {[info exists argc] && $argc > 0} {
    set target [lindex $argv 0]
    if {$target eq "sweep"} {
        set targets {150 145 140 135 130 125 100}
    } elseif {$target in {100 125 130 135 140 145 150}} {
        set targets [list $target]
    } else {
        error "Choose 100, 125, 130, 135, 140, 145, 150 or sweep"
    }
    if {$argc == 2} {set depth [lindex $argv 1]}
    if {$argc > 2 || $depth ni {16 64 256}} {error "Usage: -tclargs MHz|sweep ?16|64|256?"}
}

set stamp [clock format [clock seconds] -format %Y%m%d_%H%M%S]
set run [file join $root build nexys_${depth}_$stamp]
if {[file exists $run]} {error "Run folder already exists: $run"}
file mkdir $run
puts "Reports: $run"

proc build_market {root here out mhz depth} {
    file mkdir $out
    set part xc7a200tsbg484-1
    create_project -in_memory -part $part
    foreach name {message_parser order_store order_manager bbo_engine market_top market_demo_controller nexys_video_top} {
        read_verilog -sv [file join $root hw rtl $name.sv]
    }
    read_verilog -sv [file join $here fast_top.sv]
    read_xdc [file join $here nexys_video.xdc]
    synth_design -top fast_top -part $part -generic MHZ=$mhz -generic DEPTH=$depth
    opt_design
    place_design
    phys_opt_design
    route_design
    report_clocks -file [file join $out clocks.rpt]
    report_route_status -file [file join $out route.rpt]
    report_utilization -hierarchical -file [file join $out utilisation.rpt]
    report_timing -delay_type max -max_paths 10 -file [file join $out setup.rpt]
    report_timing -delay_type min -max_paths 10 -file [file join $out hold.rpt]
    check_timing -verbose -file [file join $out constraints.rpt]
    report_drc -file [file join $out drc.rpt]
    report_methodology -file [file join $out methodology.rpt]
    report_cdc -file [file join $out cdc.rpt]
    set timing [file join $out timing.rpt]
    report_timing_summary -delay_type min_max -report_unconstrained -file $timing

    # Verify the requested clock actually drives timed register paths.
    set found 0
    foreach clk [get_clocks] {
        set period [get_property PERIOD $clk]
        if {abs($period - 1000.0 / $mhz) < 0.002} {
            if {[llength [get_timing_paths -from $clk -to $clk -max_paths 1]]} {
                set found 1
            }
        }
    }
    if {!$found} {error "No timed paths at $mhz MHz. See $out/clocks.rpt"}

    return [timing_slacks $timing]
}

set csv [open [file join $run results.csv] w]
puts $csv "MHz,setup_ns,hold_ns,pulse_width_ns,timing"
set failed [catch {
    foreach mhz $targets {
        set out [file join $run ${mhz}MHz]
        lassign [build_market $root $here $out $mhz $depth] setup hold pulse
        set status PASS
        if {$setup < 0 || $hold < 0 || $pulse < 0} {set status FAIL}
        puts $csv "$mhz,$setup,$hold,$pulse,$status"
        flush $csv
        puts "Timing $status at $mhz MHz. Review $out"
        write_checkpoint -force [file join $out routed.dcp]
        if {$status eq "PASS"} {
            write_bitstream -force [file join $out market.bit]
            break
        }
        if {$mhz != [lindex $targets end]} {close_project}
    }
} message options]
close $csv
if {$failed} {return -options $options $message}
if {$status ne "PASS"} {error "Timing failed. See $run/results.csv"}
