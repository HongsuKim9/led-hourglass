`timescale 1ns / 1ps
// Hardware sensor interface plus application and panel-independent pixel output.
// Logical axis mapping is parameterized; confirm mounting and VDDIO before wiring.
module hourglass_sensor_top #(
    parameter integer CLOCK_HZ=12000000,SCREEN_AXIS=0,LONG_AXIS=2,
    parameter integer INVERT_SCREEN=0,INVERT_LONG=0,RASTER_MODE=0
)(
    input wire clk,rst,setting_button,
    inout wire imu_scl,imu_sda,
    output wire [2:0] state,
    output wire [15:0] set_seconds,remaining_seconds,
    output wire imu_initialized,imu_error,pose_valid,paused,fault,
    output wire pixel_valid,
    input wire pixel_ready,
    output wire [15:0] pixel_rgb565,
    output wire pixel_first,pixel_last,
    output wire [7:0] pixel_x,
    output wire [9:0] pixel_y,
    input wire raster_active,raster_frame_start,
    input wire [7:0] raster_x,
    input wire [9:0] raster_y
);
    wire sample_valid;
    wire signed [15:0] raw_x,raw_y,raw_z,raw_screen,raw_long,other_axis;
    wire signed [15:0] logical_x=INVERT_SCREEN?-raw_screen:raw_screen;
    wire signed [15:0] logical_z=INVERT_LONG?-raw_long:raw_long;
    assign raw_screen=(SCREEN_AXIS==0)?raw_x:(SCREEN_AXIS==1)?raw_y:raw_z;
    assign raw_long=(LONG_AXIS==0)?raw_x:(LONG_AXIS==1)?raw_y:raw_z;
    assign other_axis=((SCREEN_AXIS!=0)&&(LONG_AXIS!=0))?raw_x:
        ((SCREEN_AXIS!=1)&&(LONG_AXIS!=1))?raw_y:raw_z;
    qmi8658_i2c #(.CLOCK_HZ(CLOCK_HZ)) imu (
        .clk(clk),.rst(rst),.scl(imu_scl),.sda(imu_sda),.initialized(imu_initialized),
        .error(imu_error),.sample_valid(sample_valid),.ax(raw_x),.ay(raw_y),.az(raw_z),
        .gyro_x(),.gyro_y(),.gyro_z());
    hourglass_system #(.CLOCK_HZ(CLOCK_HZ),.RASTER_MODE(RASTER_MODE)) system (
        .clk(clk),.rst(rst),.setting_button(setting_button),.sample_valid(sample_valid),
        .ax(logical_x),.ay(other_axis),.az(logical_z),.state(state),.set_seconds(set_seconds),
        .remaining_seconds(remaining_seconds),.pose_valid(pose_valid),.paused(paused),.mirror(),.fault(fault),
        .pixel_valid(pixel_valid),.pixel_ready(pixel_ready),.pixel_rgb565(pixel_rgb565),
        .pixel_first(pixel_first),.pixel_last(pixel_last),.pixel_x(pixel_x),.pixel_y(pixel_y),
        .raster_active(raster_active),.raster_frame_start(raster_frame_start),.raster_x(raster_x),.raster_y(raster_y));
endmodule
