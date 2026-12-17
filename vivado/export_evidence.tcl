# Run in Vivado using Tools > Run Tcl Script with the V2 150 MHz routed.dcp open.
# Reads the open design only. No rebuild, constraint edits or device programming.
namespace eval ::nas_evidence {
    proc run {base} {
        if {[catch {current_design} design] || $design eq ""} {
            error "Open Experiment 02's 150MHz/routed.dcp first."
        }
        set clocks {}
        foreach c [get_clocks] {
            set period [get_property PERIOD $c]
            if {[string is double -strict $period] && abs($period - 1000.0/150) < 0.002} {
                if {[llength [get_timing_paths -from $c -to $c -max_paths 1]]} {
                    lappend clocks $c
                }
            }
        }
        if {![llength $clocks]} {
            error "No timed register paths at 150 MHz. Open Experiment 02's 150MHz/routed.dcp, not the 100 MHz capture project."
        }
        set stamp [clock format [clock seconds] -format %Y%m%d_%H%M%S]
        set out [file join $base NAS-Evidence-$stamp]
        if {[file exists $out]} {error "Folder already exists. Try again in a second."}
        file mkdir $out
        set f [open [file join $out index.txt] w]
        puts $f "NAS-Eng1ne | Open design: $design | Vivado [version -short]"
        puts $f "Timed 150 MHz clock(s): $clocks"
        puts $f "Reports from the open design. Verify the route and constraints. File creation does not imply a pass."
        puts $f "Review report headers for host names and local paths before sharing publicly."
        set failures {}
        foreach {name cmd} {
            timing       {report_timing_summary -delay_type min_max -report_unconstrained}
            clocks       {report_clocks}
            route        {report_route_status}
            utilisation  {report_utilization -hierarchical}
            setup        {report_timing -delay_type max -max_paths 10 -path_type full_clock_expanded}
            hold         {report_timing -delay_type min -max_paths 10 -path_type full_clock_expanded}
            constraints  {check_timing -verbose}
            drc          {report_drc}
            methodology  {report_methodology}
            cdc          {report_cdc}
        } {
            set path [file join $out $name.rpt]
            if {[catch {
                {*}$cmd -file $path
                if {![file exists $path] || ![file size $path]} {error "No output"}
            } msg]} {
                puts $f "Missing or incomplete $name.rpt: $msg"
                lappend failures $name
            } else {
                puts $f "Saved $name.rpt"
            }
        }
        foreach {title cmd} {
            Setup {report_timing -delay_type max -max_paths 10}
            Timing {report_timing_summary -delay_type min_max -report_unconstrained}
        } {
            if {[catch {{*}$cmd -name NAS_${title}_$stamp} msg]} {
                puts $f "GUI $title unavailable: $msg"
            }
        }
        close $f
        if {[llength $failures]} {puts "Check index.txt for missing reports: $failures"}
        puts "NAS reports saved here: $out"
        return $out
    }
}
::nas_evidence::run [file dirname [file normalize [info script]]]
