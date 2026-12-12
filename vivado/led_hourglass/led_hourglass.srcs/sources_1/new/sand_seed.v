`timescale 1ns / 1ps

// After reset, write one initial cell per accepted clock through the edit port.
// Keep edit_en high while waiting: this also blocks new animation frames.
// Fill the upper chamber bottom-to-top, center-out, matching the visual preview.
// All other cells are written 0. If GRAINS exceeds capacity, fill available cells.
module sand_seed #(
    parameter integer WIDTH=36,HEIGHT=128,GRAINS=1400,
    parameter integer ADDR_WIDTH=(WIDTH*HEIGHT>1)?$clog2(WIDTH*HEIGHT):1
)(
    input wire clk,rst,
    input wire grid_busy,
    output wire edit_en,
    output wire [ADDR_WIDTH-1:0] edit_addr,
    output wire edit_data,
    output wire loading,
    output reg seed_done,
    output reg [ADDR_WIDTH:0] grains_loaded
);
    localparam integer CELL_COUNT=WIDTH*HEIGHT;
    reg active;
    reg [ADDR_WIDTH-1:0] cursor;
    integer row,slot,column;
    wire is_wall;

    // cursor is a scan position; edit_addr is the actual cell address.
    always @(*) begin
        row=cursor/WIDTH;
        slot=WIDTH-1-cursor%WIDTH;
        if(slot%2==0) column=(WIDTH-1)/2-slot/2;
        else column=(WIDTH+1)/2+slot/2;
    end
    assign edit_addr=row*WIDTH+column;
    hourglass_mask #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.ADDR_WIDTH(ADDR_WIDTH)) shape (
        .cell_addr(edit_addr),.is_wall(is_wall)
    );
    assign loading=rst||active;
    assign edit_en=active&&!rst;
    assign edit_data=(row<HEIGHT/2)&&!is_wall&&(grains_loaded<GRAINS);

    always @(posedge clk) begin
        if(rst) begin
            active<=1;cursor<=CELL_COUNT-1;seed_done<=0;grains_loaded<=0;
        end else begin
            seed_done<=0;
            if(active&&!grid_busy) begin
                // This edge also writes edit_data into the animation's BRAM.
                if(edit_data) grains_loaded<=grains_loaded+1'b1;
                if(cursor==0) begin active<=0;seed_done<=1;end
                else cursor<=cursor-1'b1;
            end
        end
    end
endmodule
