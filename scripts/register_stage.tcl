# Shared portable registration. Does not create a project or silently switch one.
namespace eval ::hourglass_project {
    variable root [file dirname [file dirname [file normalize [info script]]]]
    proc register {stage} {
        variable root
        set tops [dict create \
            timer_core tb_timer_core second_tick tb_second_tick time_setting tb_time_setting \
            hourglass_timer tb_hourglass_timer hourglass_control tb_hourglass_control \
            button_input tb_button_input hourglass_buttons tb_hourglass_buttons \
            sand_grid tb_sand_grid sand_bram tb_sand_bram sand_grid_bram tb_sand_grid_bram \
            sand_animation tb_sand_animation hourglass_shape tb_sand_vessel \
            gravity_vector tb_gravity_vector gravity_step tb_gravity_step \
            sand_tilt tb_sand_tilt hourglass_scene tb_hourglass_scene sand_budget tb_sand_budget sand_budget_clock tb_sand_budget_clock sand_grid_quota tb_sand_grid_quota sand_transfer tb_sand_transfer sand_budget_lookahead tb_sand_budget_lookahead timed_capacity tb_timed_capacity hourglass_timed_scene tb_hourglass_timed_scene hourglass_sensor_top tb_hourglass_system lcd_mcu8080_write tb_lcd_mcu8080_write lcd_mcu_frame tb_lcd_mcu_frame hourglass_rgb_top tb_hourglass_system hourglass_pose tb_hourglass_pose hourglass_app tb_hourglass_app hourglass_display tb_hourglass_display hourglass_raster tb_hourglass_raster i2c_register_master tb_i2c_register_master qmi8658_control tb_qmi8658_control lcd_spi_init tb_lcd_spi_init hourglass_rgb_guard tb_hourglass_rgb_guard]
        if {![dict exists $tops $stage]} {error "Unknown stage: $stage"}
        if {[get_projects -quiet] eq ""} {error "Open a led_hourglass project first, or source scripts/create_project.tcl"}
        set actual [file normalize [file join [get_property DIRECTORY [current_project]] "[get_property NAME [current_project]].xpr"]]
        set legacy [file normalize [file join $root vivado led_hourglass led_hourglass.xpr]]
        set generated [file normalize [file join $root build vivado led_hourglass led_hourglass.xpr]]
        if {![string equal -nocase $actual $legacy] && ![string equal -nocase $actual $generated]} {
            error "The open project does not belong to this checkout"
        }
        set source_dir [file join $root vivado led_hourglass led_hourglass.srcs sources_1 new]
        set test_dir [file join $root vivado led_hourglass led_hourglass.srcs sim_1 new]
        set sources [lsort [glob -nocomplain -directory $source_dir *.v]]
        set tests [lsort [glob -nocomplain -directory $test_dir tb_*.v]]
        set top [dict get $tops $stage]
        if {![file exists [file join $test_dir ${top}.v]]} {error "Missing testbench: $top"}
        if {[catch {close_sim} message]} {
            if {![string match "*No active Vivado Simulator simulation*" $message]} {error $message}
        }
        foreach path $sources {if {[llength [get_files -quiet $path]]==0} {add_files -fileset sources_1 $path}}
        foreach path $tests {if {[llength [get_files -quiet $path]]==0} {add_files -fileset sim_1 $path}}
        # Preserve old timer integration entry points; sand helpers keep design top.
        if {$stage in {hourglass_control hourglass_buttons button_input sand_grid hourglass_timed_scene hourglass_sensor_top hourglass_rgb_top}} {
            set_property top $stage [get_filesets sources_1]
        }
        set_property top $top [get_filesets sim_1]
        update_compile_order -fileset sources_1
        update_compile_order -fileset sim_1
        puts "SETUP_PASS: stage=$stage simulation_top=$top"
    }
}
