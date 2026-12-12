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
    input wire signed [9:0] gx, gy,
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
    wire animation_tick, grid_busy, move_valid, update_event;
    wire signed [1:0] move_x, move_y;

    // Reuse the clock counter. Its output name is tick_1s, but the parameter
    // determines the actual interval: here it is 1/30 second, not one second.
    second_tick #(.CYCLES_PER_TICK(CYCLES_PER_FRAME)) frame_clock (
        .clk(clk), .rst(rst), .clear(1'b0), .enable(1'b1),
        .tick_1s(animation_tick)
    );

    // Compute a move first. The grid samples the stable move at the next edge.
    assign update_event = animation_tick && !grid_busy && !move_valid && !edit_en;
    gravity_step gravity (
        .clk(clk), .rst(rst), .update_event(update_event), .gx(gx), .gy(gy),
        .move_x(move_x), .move_y(move_y), .move_valid(move_valid)
    );
    assign frame_start = move_valid && !grid_busy && !edit_en && !rst;
    assign busy = grid_busy || move_valid;

    sand_grid_bram #(.WIDTH(WIDTH), .HEIGHT(HEIGHT), .VESSEL_WALLS(VESSEL_WALLS), .ADDR_WIDTH(ADDR_WIDTH)) grid (
        .clk(clk), .rst(rst), .step_event(frame_start),
        .move_x(move_x), .move_y(move_y),
        .edit_en(edit_en && !move_valid), .edit_addr(edit_addr), .edit_data(edit_data),
        .read_en(read_en), .read_addr(read_addr), .read_data(read_data), .read_wall(read_wall),
        .busy(grid_busy), .frame_done(frame_done)
    );
endmodule
