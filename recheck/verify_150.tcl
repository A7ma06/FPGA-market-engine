# Run in a fresh Vivado session. Leaves the routed design open for inspection.
set root [file dirname [file dirname [file normalize [info script]]]]
set stamp [clock format [clock seconds] -format %Y%m%d_%H%M%S]
set out [file join $root build recheck_$stamp]
if {[file exists $out]} {error "Run folder already exists. Try again in one second."}
puts "Reports: $out"
proc build_recheck {root out mhz} {
    file mkdir $out
    set part xc7a200tsbg484-1
    create_project -in_memory -part $part
    foreach name {message_parser order_store order_manager bbo_engine market_top market_demo_controller nexys_video_top} {
        read_verilog -sv [file join $root rtl $name.sv]
    }
    read_verilog -sv [file join $root recheck fast_top.sv]
    read_xdc [file join $root recheck nexys_video.xdc]
    synth_design -top fast_top -part $part -generic MHZ=$mhz -generic DEPTH=16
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


lassign [build_recheck $root $out 150] setup hold pulse
set status PASS
if {$setup < 0 || $hold < 0 || $pulse < 0} {set status FAIL}
set f [open [file join $out results.csv] w]
puts $f "MHz,setup_ns,hold_ns,pulse_width_ns,timing"
puts $f "150,$setup,$hold,$pulse,$status"
close $f
write_checkpoint -force [file join $out routed.dcp]
catch {report_timing -delay_type max -max_paths 10 -name Paths_$stamp}
catch {report_timing_summary -delay_type min_max -report_unconstrained -name Timing_$stamp}
puts "Timing $status. Check all reports in $out"
foreach {file rule} {drc.rpt CFGBVS-1 methodology.rpt LUTAR-1} {
    set fd [open [file join $out $file] r]
    set body [read $fd]
    close $fd
    if {[string first $rule $body] >= 0} {
        puts "Review $rule in $file"
    }
}
if {$status eq "PASS"} {
    write_bitstream -force [file join $out market.bit]
}
puts "Recheck complete. Review reports before programming. Files: $out"
