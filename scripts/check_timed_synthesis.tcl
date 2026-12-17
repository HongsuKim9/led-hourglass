# Run in a fresh batch session; never close a user's open project.
set root [file dirname [file dirname [file normalize [info script]]]]
if {[get_projects -quiet] ne ""} {error "Use a fresh Vivado batch session for this check"}
if {[catch {
    create_project -in_memory -part xc7a35tcpg236-1
    set rtl [file join $root vivado led_hourglass led_hourglass.srcs sources_1 new]
    read_verilog [lsort [glob -directory $rtl *.v]]
    synth_design -mode out_of_context -top hourglass_timed_scene -part xc7a35tcpg236-1
    set reports [file join $root .local timed-synthesis]
    file mkdir $reports
    report_utilization -file [file join $reports utilization.rpt]
    puts "TIMED_SYNTH_PASS: hourglass_timed_scene, native defaults"
    close_project
} message]} {puts stderr "TIMED_SYNTH_FAIL: $message"; exit 1}
exit 0
