# Generic bus/frame logic only; this is not an initialized panel design.
set root [file dirname [file dirname [file normalize [info script]]]]
if {[get_projects -quiet] ne ""} {error "Use a fresh Vivado batch session"}
if {[catch {
    set rtl [file join $root vivado led_hourglass led_hourglass.srcs sources_1 new]
    set reports [file join $root .local mcu-synthesis]
    file mkdir $reports
    foreach {top generics} {
        lcd_mcu8080_write {CONFIG_CONFIRMED=1}
        lcd_mcu_frame {CONFIG_CONFIRMED=1 PREFIX_WORDS=2}
    } {
        create_project -in_memory -part xc7a35tcpg236-1
        read_verilog [file join $rtl ${top}.v]
        synth_design -mode out_of_context -top $top -generic $generics -part xc7a35tcpg236-1
        report_utilization -file [file join $reports ${top}.rpt]
        puts "MCU_SYNTH_PASS: $top (enabled test configuration; no vendor commands)"
        close_project
    }
} message]} {puts stderr "MCU_SYNTH_FAIL: $message"; exit 1}
exit 0
