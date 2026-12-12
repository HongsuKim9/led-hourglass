`timescale 1ns / 1ps

module hourglass_control #(
    parameter integer CYCLES_PER_TICK = 12_000_000
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        next_event,
    input  wire        flip_event,
    input  wire        pause_req,
    input  wire        animation_done,
    output wire [15:0] set_seconds,
    output wire [15:0] remaining_seconds,
    output wire [1:0]  state
);

    localparam IDLE = 2'b00;
    wire setting_enable;

    // A simultaneous flip takes priority over a time-setting button event.
    assign setting_enable = (state == IDLE) && !flip_event;

    time_setting u_time_setting (
        .clk(clk),
        .rst(rst),
        .enable(setting_enable),
        .next_event(next_event),
        .set_seconds(set_seconds)
    );

    hourglass_timer #(
        .CYCLES_PER_TICK(CYCLES_PER_TICK)
    ) u_hourglass_timer (
        .clk(clk),
        .rst(rst),
        .set_seconds(set_seconds),
        .flip_event(flip_event),
        .pause_req(pause_req),
        .animation_done(animation_done),
        .remaining_seconds(remaining_seconds),
        .state(state)
    );

endmodule
