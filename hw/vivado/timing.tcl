# Extract WNS, WHS and WPWS from the design-wide timing summary.
proc timing_slacks {timing} {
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
