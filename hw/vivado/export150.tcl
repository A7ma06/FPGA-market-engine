# Use with the captured waveform active, in the same open nas150 project.
if {[get_property NAME [current_project]] ne "nas150"} {error "Open the nas150 project used for capture"}
set folder [file join [get_property DIRECTORY [current_project]] evidence]
if {![file exists [file join $folder engine.rpt]]} {error "Select the original build project"}
set capture [current_hw_ila_data]
if {[llength $capture] != 1} {error "Select the completed waveform in Hardware Manager"}
set dest [file join $folder replay_[clock format [clock seconds] -format %H%M%S].csv]
write_hw_ila_data -csv_file $dest $capture
puts "Saved $dest. Add your photo and zip this evidence folder."
