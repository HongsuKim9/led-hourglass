`timescale 1ns / 1ps
// LEGACY RGB EXPERIMENT: not the 30-pin SPI/MCU module in the supplied PDF.
// Preserved for regression only; see docs/panel-hd338003c30.md.
// Clock/voltage/polarities/init must be confirmed
// before setting PANEL_CONFIG_CONFIRMED=1. Default is deliberately inactive.
module hourglass_rgb_top #(
    parameter integer CLOCK_HZ=12000000,PANEL_CONFIG_CONFIRMED=0,
    parameter integer INIT_WORDS=0,SPI_WORD_BITS=9,SPI_MODE=0,SPI_HZ=1000000,
    parameter INIT_FILE="",
    parameter [32*((INIT_WORDS>0)?INIT_WORDS:1)-1:0] INIT_DATA=0,
    parameter integer H_SYNC=10,H_BACK=20,H_FRONT=20,V_SYNC=2,V_BACK=10,V_FRONT=4,
    parameter integer HS_ACTIVE_HIGH=0,VS_ACTIVE_HIGH=0,DE_ACTIVE_HIGH=1,PCLK_INVERT=1,
    parameter integer SCREEN_AXIS=0,LONG_AXIS=2,INVERT_SCREEN=0,INVERT_LONG=0,
    parameter integer STARTUP_RESET_CYCLES=CLOCK_HZ/100,
    parameter integer POWER_WAIT_CYCLES=CLOCK_HZ/100,RESET_LOW_CYCLES=CLOCK_HZ/1000,
    parameter integer RESET_WAIT_CYCLES=CLOCK_HZ/10,BACKLIGHT_WAIT_CYCLES=CLOCK_HZ/5
)(
    input wire clk,rst,setting_button,
    inout wire imu_scl,imu_sda,
    output wire [17:0] lcd_rgb,
    output wire lcd_pclk,lcd_de,lcd_hsync,lcd_vsync,lcd_reset_n,lcd_cs_n,lcd_sck,lcd_sda,
    output wire panel_power_en,backlight_en,configuration_missing,
    output wire [2:0] state,
    output wire [15:0] set_seconds,remaining_seconds,
    output wire fault,imu_error,pose_valid
);
    wire raster_active,frame_start,pixel_valid,initialized,init_error;
    wire [7:0] x;wire [9:0] y;wire [15:0] rgb565;
    wire system_fault;
    // FPGA configuration initializes these registers; hold all logic in reset
    // briefly even when the external reset button is never pressed at power-on.
    reg [$clog2(STARTUP_RESET_CYCLES+1)-1:0] startup_count=0;
    reg startup_ready=0;
    wire core_rst=rst||!startup_ready;
    always @(posedge clk)begin
        if(rst)begin startup_count<=0;startup_ready<=0;end
        else if(!startup_ready)begin
            if(startup_count==STARTUP_RESET_CYCLES-1)startup_ready<=1;
            else startup_count<=startup_count+1'b1;
        end
    end
    assign fault=system_fault||init_error;
    lcd_spi_init #(.CLOCK_HZ(CLOCK_HZ),.SPI_HZ(SPI_HZ),.CONFIG_CONFIRMED(PANEL_CONFIG_CONFIRMED),
        .PROFILE_WORDS(INIT_WORDS),.PROFILE_FILE(INIT_FILE),.PROFILE_DATA(INIT_DATA),
        .WORD_BITS(SPI_WORD_BITS),.SPI_MODE(SPI_MODE),.POWER_WAIT_CYCLES(POWER_WAIT_CYCLES),
        .RESET_LOW_CYCLES(RESET_LOW_CYCLES),.RESET_WAIT_CYCLES(RESET_WAIT_CYCLES),
        .BACKLIGHT_WAIT_CYCLES(BACKLIGHT_WAIT_CYCLES)) init (
        .clk(clk),.rst(core_rst),.power_en(panel_power_en),.reset_n(lcd_reset_n),.backlight_en(backlight_en),
        .cs_n(lcd_cs_n),.sck(lcd_sck),.sda(lcd_sda),.initialized(initialized),.error(init_error),
        .configuration_missing(configuration_missing));
    lcd_rgb_timing #(.H_SYNC(H_SYNC),.H_BACK(H_BACK),.H_FRONT(H_FRONT),.V_SYNC(V_SYNC),.V_BACK(V_BACK),.V_FRONT(V_FRONT),
        .HS_ACTIVE_HIGH(HS_ACTIVE_HIGH),.VS_ACTIVE_HIGH(VS_ACTIVE_HIGH),.DE_ACTIVE_HIGH(DE_ACTIVE_HIGH),
        .PCLK_INVERT(PCLK_INVERT),.CONFIG_CONFIRMED(PANEL_CONFIG_CONFIRMED)) timing (
        .clk(clk),.rst(core_rst),.initialized(initialized),.raster_active(raster_active),.raster_frame_start(frame_start),
        .raster_x(x),.raster_y(y),.pixel_valid(pixel_valid),.pixel_rgb565(rgb565),
        .pclk(lcd_pclk),.de(lcd_de),.hsync(lcd_hsync),.vsync(lcd_vsync),.rgb666(lcd_rgb));
    hourglass_sensor_top #(.CLOCK_HZ(CLOCK_HZ),.RASTER_MODE(1),.SCREEN_AXIS(SCREEN_AXIS),.LONG_AXIS(LONG_AXIS),
        .INVERT_SCREEN(INVERT_SCREEN),.INVERT_LONG(INVERT_LONG)) system (
        .clk(clk),.rst(core_rst),.setting_button(setting_button),.imu_scl(imu_scl),.imu_sda(imu_sda),
        .state(state),.set_seconds(set_seconds),.remaining_seconds(remaining_seconds),.imu_initialized(),
        .imu_error(imu_error),.pose_valid(pose_valid),.paused(),.fault(system_fault),.pixel_valid(pixel_valid),
        .pixel_ready(1'b1),.pixel_rgb565(rgb565),.pixel_first(),.pixel_last(),.pixel_x(),.pixel_y(),
        .raster_active(raster_active),.raster_frame_start(frame_start),.raster_x(x),.raster_y(y));
endmodule
