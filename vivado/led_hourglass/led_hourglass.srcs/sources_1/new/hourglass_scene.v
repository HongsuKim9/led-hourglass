`timescale 1ns / 1ps

// Sand scene only: reset -> grid clear -> automatic seed -> periodic animation.
// Timer FSM, LCD transport and IMU acquisition are not connected here yet.
module hourglass_scene #(
    parameter integer WIDTH=36,HEIGHT=128,GRAINS=1400,
    parameter integer CYCLES_PER_FRAME=400_000,
    parameter integer ADDR_WIDTH=(WIDTH*HEIGHT>1)?$clog2(WIDTH*HEIGHT):1
)(
    input wire clk,rst,
    input wire signed [9:0] gx,gy,
    input wire read_en,
    input wire [ADDR_WIDTH-1:0] read_addr,
    output wire read_data,read_wall,
    output wire busy,loading,seed_done,frame_start,frame_done,
    output wire [ADDR_WIDTH:0] grains_loaded
);
    wire edit_en,edit_data,animation_busy;
    wire [ADDR_WIDTH-1:0] edit_addr;
    sand_seed #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.GRAINS(GRAINS),.ADDR_WIDTH(ADDR_WIDTH)) seed (
        .clk(clk),.rst(rst),.grid_busy(animation_busy),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .loading(loading),.seed_done(seed_done),.grains_loaded(grains_loaded)
    );
    sand_animation #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.VESSEL_WALLS(1),
        .CYCLES_PER_FRAME(CYCLES_PER_FRAME),.ADDR_WIDTH(ADDR_WIDTH)) animation (
        .clk(clk),.rst(rst),.gx(gx),.gy(gy),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .read_en(read_en&&!loading),.read_addr(read_addr),
        .read_data(read_data),.read_wall(read_wall),.busy(animation_busy),
        .frame_start(frame_start),.frame_done(frame_done)
    );
    assign busy=loading||animation_busy;
endmodule
