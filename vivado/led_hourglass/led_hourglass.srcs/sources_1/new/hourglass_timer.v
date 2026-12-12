`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/19 22:56:50
// Design Name: 
// Module Name: hourglass_timer
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module hourglass_timer #(
    parameter integer CYCLES_PER_TICK = 12_000_000
)(
    input  wire        clk,
    input  wire        rst,

    input  wire [15:0] set_seconds,
    input  wire        flip_event,
    input  wire        pause_req,
    input  wire        animation_done,

    output wire [15:0] remaining_seconds,
    output wire [1:0]  state
);

    // timer_core와 같은 상태 번호를 사용한다.
    localparam IDLE      = 2'b00;
    localparam RUNNING   = 2'b01;
    localparam RESETTING = 2'b11;

    wire tick_1s;
    wire counter_enable;
    wire counter_clear;

    // 진행 중이며 정지·취소 요청이 없을 때만 센다.
    assign counter_enable =
        (state == RUNNING) &&
        !pause_req &&
        !flip_event &&
        (remaining_seconds != 0);

    // 대기·취소 상태 또는 뒤집기 시 중간 카운트를 초기화한다.
    assign counter_clear =
        (state == IDLE) ||
        (state == RESETTING) ||
        flip_event;

    second_tick #(
        .CYCLES_PER_TICK(CYCLES_PER_TICK)
    ) u_second_tick (
        .clk(clk),
        .rst(rst),
        .clear(counter_clear),
        .enable(counter_enable),
        .tick_1s(tick_1s)
    );

    timer_core u_timer_core (
        .clk(clk),
        .rst(rst),
        .tick_1s(tick_1s),
        .set_seconds(set_seconds),
        .flip_event(flip_event),
        .pause_req(pause_req),
        .animation_done(animation_done),
        .remaining_seconds(remaining_seconds),
        .state(state)
    );

endmodule
