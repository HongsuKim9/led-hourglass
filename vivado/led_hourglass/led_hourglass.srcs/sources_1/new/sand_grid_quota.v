`timescale 1ns / 1ps

// Controlled grid, not yet a complete timer/seed/IMU/LCD top.
// At session start ALL grains must be in the chosen source half.
// quota_clear is accepted only while !busy; it latches source_bottom.
// Edits are for setup only; editing a live session invalidates its accounting.
module sand_grid_quota #(
    parameter integer WIDTH=36, HEIGHT=128, TOTAL_GRAINS=1400,
    parameter integer VESSEL_WALLS=1,
    parameter integer ADDR_WIDTH=(WIDTH*HEIGHT>1)?$clog2(WIDTH*HEIGHT):1,
    parameter integer COUNT_WIDTH=(TOTAL_GRAINS>0)?$clog2(TOTAL_GRAINS+1):1
)(
    input wire clk,rst,step_event,
    input wire signed [1:0] move_x,move_y,
    input wire quota_clear,source_bottom,transfer_enable,
    input wire [COUNT_WIDTH-1:0] target_grains,
    input wire edit_en,
    input wire [ADDR_WIDTH-1:0] edit_addr,
    input wire edit_data,read_en,
    input wire [ADDR_WIDTH-1:0] read_addr,
    output wire read_data,read_wall,busy,frame_done,
    output reg [COUNT_WIDTH-1:0] transferred_grains,
    output wire crossing_forward,crossing_reverse
);
    reg session_source_bottom;
    wire crossing_down,crossing_up;
    wire forward_allowed=transfer_enable && !quota_clear &&
        (transferred_grains<target_grains) && (transferred_grains<TOTAL_GRAINS);
    wire reverse_allowed=transfer_enable && !quota_clear && (transferred_grains!=0);
    wire allow_down=session_source_bottom?reverse_allowed:forward_allowed;
    wire allow_up=session_source_bottom?forward_allowed:reverse_allowed;

    assign crossing_forward=session_source_bottom?crossing_up:crossing_down;
    assign crossing_reverse=session_source_bottom?crossing_down:crossing_up;

    always @(posedge clk) begin
        if(rst) begin
            transferred_grains<=0;
            session_source_bottom<=0;
        end else if(quota_clear&&!busy) begin
            transferred_grains<=0;
            session_source_bottom<=source_bottom;
        end else if(crossing_forward)
            transferred_grains<=transferred_grains+1'b1;
        else if(crossing_reverse)
            transferred_grains<=transferred_grains-1'b1;
    end

    sand_grid_bram #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),
        .VESSEL_WALLS(VESSEL_WALLS),.ADDR_WIDTH(ADDR_WIDTH),
        .CONTROLLED_TRANSFER(1)) grid (
        .clk(clk),.rst(rst),.step_event(step_event&&!quota_clear),
        .move_x(move_x),.move_y(move_y),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),
        .read_wall(read_wall),.busy(busy),.frame_done(frame_done),
        .allow_down(allow_down),.allow_up(allow_up),
        .crossing_down(crossing_down),.crossing_up(crossing_up)
    );
endmodule
