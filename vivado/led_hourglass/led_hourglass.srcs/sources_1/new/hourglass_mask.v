`timescale 1ns / 1ps

// Read-only vessel geometry; no sand is stored here.
// 36x128 exactly matches the approved browser prototype (rounded smoothstep).
// Other grid sizes sample the same outline at cell centers.
module hourglass_mask #(
    parameter integer WIDTH=36,
    parameter integer HEIGHT=128,
    parameter integer ADDR_WIDTH=(WIDTH*HEIGHT>1)?$clog2(WIDTH*HEIGHT):1
)(
    input wire [ADDR_WIDTH-1:0] cell_addr,
    output reg is_wall
);
    integer x,y,edge_row,margin;
    always @(*) begin
        x=cell_addr%WIDTH;
        y=cell_addr/WIDTH;
        if(WIDTH!=36) x=((2*x+1)*36)/(2*WIDTH);
        if(HEIGHT!=128) y=((2*y+1)*128)/(2*HEIGHT);
        if(y<64) edge_row=y;
        else edge_row=127-y;
        case(edge_row)
            41,42: margin=1;
            43: margin=2;
            44,45: margin=3;
            46: margin=4;
            47: margin=5;
            48: margin=6;
            49: margin=7;
            50: margin=8;
            51: margin=9;
            52: margin=10;
            53: margin=11;
            54: margin=12;
            55: margin=13;
            56,57: margin=14;
            58,59: margin=15;
            60,61,62,63: margin=16;
            default: margin=0;
        endcase
        is_wall=(cell_addr>=WIDTH*HEIGHT)||(x<margin)||(x>=36-margin);
    end
endmodule
