# Run from any directory: vivado -mode batch -source <checkout>/scripts/create_project.tcl
set repo_root [file dirname [file dirname [file normalize [info script]]]]
set project_dir [file join $repo_root build vivado led_hourglass]
set project_file [file join $project_dir led_hourglass.xpr]
if {[get_projects -quiet] ne ""} {error "A project is already open. Use a registration script, or close it first."}
if {[file exists $project_file]} {
    open_project $project_file
} else {
    create_project led_hourglass $project_dir -part xc7a35tcpg236-1
}
set source_dir [file join $repo_root vivado led_hourglass led_hourglass.srcs sources_1 new]
set test_dir [file join $repo_root vivado led_hourglass led_hourglass.srcs sim_1 new]
foreach path [lsort [glob -directory $source_dir *.v]] {
    if {[llength [get_files -quiet $path]]==0} {add_files -fileset sources_1 $path}
}
foreach path [lsort [glob -directory $test_dir tb_*.v]] {
    if {[llength [get_files -quiet $path]]==0} {add_files -fileset sim_1 $path}
}
set clock_file [file join $repo_root constraints clock_12mhz.xdc]
if {[llength [get_files -quiet $clock_file]]==0} {add_files -fileset constrs_1 $clock_file}
set_property top hourglass_sensor_top [get_filesets sources_1]
set_property top tb_hourglass_system [get_filesets sim_1]
set_property target_simulator XSim [current_project]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "PROJECT_READY: $project_file"
puts "Simulation top = tb_hourglass_system; Panel-independent RGB565 stream; actual 30-pin MCU panel initialization, voltage and board pins are pending."
