# vivado -mode batch -source vivado/fine_sweep.tcl
# Optional single target: append -tclargs 140
set root [file dirname [file dirname [file normalize [info script]]]]
set targets {150 145 140 135 130 125}
if {[info exists argc] && $argc > 0} {
    if {$argc != 1 || [lindex $argv 0] ni $targets} {
        error "Choose one frequency from $targets or omit -tclargs for the sweep"
    }
    set targets [list [lindex $argv 0]]
}

# Keep each invocation separate so a stale bitstream cannot be selected.
set run [file join $root build fine_[clock format [clock seconds] -format %Y%m%d_%H%M%S]]
if {[file exists $run]} {error "Run folder already exists: $run"}
file mkdir $run
set csv [open [file join $run results.csv] w]
puts $csv "MHz,setup_ns,hold_ns,pulse_width_ns,status"
flush $csv
puts "Results: $run"

proc build_market_target {root out mhz} {
    file mkdir $out
    set part xc7a200tsbg484-1
    create_project -in_memory -part $part
    foreach name {message_parser order_store order_manager bbo_engine market_top market_demo_controller nexys_video_top} {
        read_verilog -sv [file join $root rtl $name.sv]
    }
    read_verilog -sv [file join $root vivado fast_top.sv]
    read_xdc [file join $root vivado nexys_video.xdc]
    synth_design -top fast_top -part $part -generic MHZ=$mhz -generic DEPTH=16
    opt_design
    place_design
    phys_opt_design
    route_design
    report_clocks -file [file join $out clocks.rpt]
    report_route_status -file [file join $out route.rpt]
    report_utilization -hierarchical -file [file join $out utilisation.rpt]
    report_timing -delay_type max -max_paths 10 -file [file join $out top10.rpt]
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

    # Read the design-wide WNS, WHS and WPWS. Fail closed on an unknown format.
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

set winner ""
foreach mhz $targets {
    set out [file join $run ${mhz}MHz]
    puts "Trying $mhz MHz with 16 slots"
    if {[catch {build_market_target $root $out $mhz} slacks]} {
        puts stderr "Build error at $mhz MHz: $slacks"
        puts $csv "$mhz,,,,ERROR"
        flush $csv
        catch {close_project}
        if {[llength $targets] == 1} {error $slacks}
        continue
    }
    lassign $slacks setup hold pulse
    if {$setup >= 0 && $hold >= 0 && $pulse >= 0} {
        write_checkpoint -force [file join $out routed.dcp]
        write_bitstream -force [file join $out market.bit]
        set winner $mhz
        puts $csv "$mhz,$setup,$hold,$pulse,PASS"
    } else {
        puts $csv "$mhz,$setup,$hold,$pulse,FAIL"
    }
    flush $csv
    close_project
    if {$winner ne ""} {break}
}
close $csv
if {$winner eq ""} {error "No passing build in this run. Keep Experiment 01 at 125 MHz. See $run/results.csv and the Vivado log"}
puts "Passing target: $winner MHz. Review $out/timing.rpt before programming."
puts "Bitstream: $out/market.bit"
