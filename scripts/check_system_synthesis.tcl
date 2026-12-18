# Resource check with ALL sensor/application/render outputs observable.
# The disabled physical-panel top would optimize away unconfigured outputs.
set root [file dirname [file dirname [file normalize [info script]]]]
if {[get_projects -quiet] ne ""} {error "Use a fresh Vivado batch session"}
if {[catch {
    create_project -in_memory -part xc7a35tcpg236-1
    set rtl [file join $root vivado led_hourglass led_hourglass.srcs sources_1 new]
    read_verilog [lsort [glob -directory $rtl *.v]]
    # Preserve the physical open-drain I2C I/O buffers. OOC synthesis omits
    # IOBUF insertion and can otherwise convert nested tristates to logic.
    synth_design -top hourglass_sensor_top -generic {RASTER_MODE=0} -part xc7a35tcpg236-1
    if {[llength [get_cells -hier -filter {REF_NAME == IOBUF}]] != 2} {
        error "Expected two physical open-drain I2C IOBUF cells"
    }
    set reports [file join $root .local system-stream-synthesis]
    file mkdir $reports
    report_utilization -file [file join $reports utilization.rpt]
    puts "SYSTEM_SYNTH_PASS: sensor + product control + sand + coherent ready/valid stream renderer"
    close_project
} message]} {puts stderr "SYSTEM_SYNTH_FAIL: $message"; exit 1}
exit 0
