`timescale 1ns / 1ps
// Single-face USB-powered application, up to a panel-independent pixel interface.
// IMU mounting must map raw acceleration to ax=screen-right, az=long-axis.
module hourglass_system #(
    parameter integer CLOCK_HZ=12000000,GRAINS=1400,
    parameter integer DEBOUNCE_CYCLES=120000,POSE_DWELL_SAMPLES=20,
    parameter integer RESET_HOLD_CYCLES=CLOCK_HZ/2,RASTER_MODE=0
)(
    input wire clk,rst,setting_button,sample_valid,
    input wire signed [15:0] ax,ay,az,
    output wire [2:0] state,
    output wire [15:0] set_seconds,remaining_seconds,
    output wire pose_valid,paused,mirror,fault,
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
    localparam CW=(GRAINS>0)?$clog2(GRAINS+1):1;
    wire signed [9:0] pose_x,pose_y;
    wire signed [9:0] scene_x=mirror?-pose_x:pose_x;
    wire signed [9:0] scene_y=mirror?-pose_y:pose_y;
    wire flip_event,pose_pause,pose_negative,setting_event;
    wire clear_scene,start_scene,pause_scene,scene_ready,start_accepted,loading,scene_busy;
    wire scene_done,scene_fault,deadline_miss,frame_done;
    wire display_hold,read_en,read_ready,read_valid,read_data;
    wire [12:0] read_addr;
    wire [CW-1:0] left,right;
    wire [20:0] elapsed;
    reg previous_loading;
    wire [15:0] shown_seconds=(state==1)?set_seconds:remaining_seconds;
    assign fault=scene_fault||deadline_miss;
    assign paused=pause_scene;
    always @(posedge clk)if(rst)previous_loading<=1;else previous_loading<=loading;
    button_input #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)) button (
        .clk(clk),.rst(rst),.button_in(setting_button),.button_level(),.press_event(setting_event));
    hourglass_pose #(.CLOCK_HZ(CLOCK_HZ),.DWELL_SAMPLES(POSE_DWELL_SAMPLES)) pose (
        .clk(clk),.rst(rst),.sample_valid(sample_valid),.ax(ax),.ay(ay),.az(az),
        .gx(pose_x),.gy(pose_y),.pose_valid(pose_valid),.pause_req(pose_pause),
        .flip_event(flip_event),.negative_end_up(pose_negative));
    hourglass_app #(.CLOCK_HZ(CLOCK_HZ),.RESET_HOLD_CYCLES(RESET_HOLD_CYCLES)) app (
        .clk(clk),.rst(rst),.setting_event(setting_event),.flip_event(flip_event),
        .pose_valid(pose_valid),.pause_req(pose_pause),.pose_negative(pose_negative),
        .scene_loading(loading),.scene_start_ready(scene_ready),.scene_start_accepted(start_accepted),
        .scene_done(scene_done),.scene_fault(fault),.state(state),.set_seconds(set_seconds),
        .scene_clear(clear_scene),.mirror(mirror),.scene_start(start_scene),.scene_pause(pause_scene));
    hourglass_timed_scene #(.GRAINS(GRAINS),.CYCLES_PER_UPDATE(CLOCK_HZ/30),.ENABLE_DISPLAY_HOLD(1)) scene (
        .clk(clk),.rst(rst),.clear(clear_scene),.start_event(start_scene),.pause_req(pause_scene),
        .set_seconds(set_seconds),.gx(scene_x),.gy(scene_y),.read_en(read_en),.read_addr(read_addr),
        .read_ready(read_ready),.read_data(read_data),.read_wall(),.read_valid(read_valid),
        .busy(scene_busy),.loading(loading),.start_ready(scene_ready),.start_accepted(start_accepted),
        .active(),.time_done(),.done(scene_done),.fault(scene_fault),.deadline_miss(deadline_miss),
        .remaining_seconds(remaining_seconds),.elapsed_updates(elapsed),
        .target_grains(),.departure_target(),.in_flight(),.launched_grains(),.delivered_grains(),.corrected_grains(),
        .launch_event(),.arrival_event(),.event_outlet(),.event_corrected(),.frame_start(),.frame_done(frame_done),
        .display_hold(display_hold),.flight_left(left),.flight_right(right));
    hourglass_display #(.COUNT_WIDTH(CW),.RASTER_MODE(RASTER_MODE)) display (
        .clk(clk),.rst(rst),.invalidate(clear_scene),
        .update_event(frame_done||(previous_loading&&!loading)),
        .scene_busy(scene_busy),.scene_loading(loading),.display_hold(display_hold),
        .scene_read_en(read_en),.scene_read_addr(read_addr),.scene_read_ready(read_ready),
        .scene_read_valid(read_valid),.scene_read_data(read_data),.mirror(mirror),
        .flight_left(left),.flight_right(right),.elapsed_updates(elapsed),.display_seconds(shown_seconds),
        .pixel_valid(pixel_valid),.pixel_ready(pixel_ready),.pixel_rgb565(pixel_rgb565),
        .pixel_first(pixel_first),.pixel_last(pixel_last),.pixel_x(pixel_x),.pixel_y(pixel_y),.snapshot_ready(),
        .raster_active(raster_active),.raster_frame_start(raster_frame_start),.raster_x(raster_x),.raster_y(raster_y));
endmodule
