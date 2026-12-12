`timescale 1ns / 1ps

// Periodically advance the sand, independently of the timer FSM.
// 12 MHz / 400,000 = 30 requested frames per second.
// Busy/edit ticks are skipped, not queued. External reads/edits require !busy.
module sand_animation #(
    parameter integer WIDTH = 36,
    parameter integer HEIGHT = 128,
    parameter integer VESSEL_WALLS = 1,
    parameter integer CYCLES_PER_FRAME = 400_000,
    parameter integer ADDR_WIDTH = (WIDTH*HEIGHT > 1) ? $clog2(WIDTH*HEIGHT) : 1
)(
    input wire clk, rst,
    input wire edit_en,
    input wire [ADDR_WIDTH-1:0] edit_addr,
    input wire edit_data,
    input wire read_en,
    input wire [ADDR_WIDTH-1:0] read_addr,
    output wire read_data,
    output wire read_wall,
    output wire busy,
    output wire frame_start,
    output wire frame_done
);
    wire animation_tick;

    // Reuse the clock counter. Its output name is tick_1s, but the parameter
    // determines the actual interval: here it is 1/30 second, not one second.
    second_tick #(.CYCLES_PER_TICK(CYCLES_PER_FRAME)) frame_clock (
        .clk(clk), .rst(rst), .clear(1'b0), .enable(1'b1),
        .tick_1s(animation_tick)
    );

    assign frame_start = animation_tick && !busy && !edit_en;

    sand_grid_bram #(.WIDTH(WIDTH), .HEIGHT(HEIGHT), .VESSEL_WALLS(VESSEL_WALLS), .ADDR_WIDTH(ADDR_WIDTH)) grid (
        .clk(clk), .rst(rst), .step_event(frame_start),
        .edit_en(edit_en), .edit_addr(edit_addr), .edit_data(edit_data),
        .read_en(read_en), .read_addr(read_addr), .read_data(read_data), .read_wall(read_wall),
        .busy(busy), .frame_done(frame_done)
    );
endmodule
