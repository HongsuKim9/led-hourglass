`timescale 1ns / 1ps

// Read-only vessel geometry; no sand is stored here.
// 36x128: approved two-cell neck, round(17*smoothstep((edge-36)/26)).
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
            39,40: margin=1;
            41,42: margin=2;
            43: margin=3;
            44: margin=4;
            45: margin=5;
            46: margin=6;
            47: margin=7;
            48: margin=8;
            49,50: margin=9;
            51: margin=10;
            52: margin=11;
            53: margin=12;
            54: margin=13;
            55: margin=14;
            56,57: margin=15;
            58,59: margin=16;
            60,61,62,63: margin=17;
            default: margin=0;
        endcase
        is_wall=(cell_addr>=WIDTH*HEIGHT)||(x<margin)||(x>=36-margin);
    end
endmodule
