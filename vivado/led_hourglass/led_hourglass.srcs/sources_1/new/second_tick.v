`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/12 17:10:50
// Design Name: 
// Module Name: second_tick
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


module second_tick #(
    parameter integer CYCLES_PER_TICK = 12_000_000
)(
    input  wire clk,
    input  wire rst,
    input  wire clear,
    input  wire enable,
    output wire tick_1s
    );
    
    localparam integer COUNT_WIDTH =
        (CYCLES_PER_TICK > 1) ? $clog2(CYCLES_PER_TICK) : 1;

    localparam [COUNT_WIDTH-1:0] LAST_COUNT = CYCLES_PER_TICK - 1;

    reg [COUNT_WIDTH-1:0] count;

    assign tick_1s = !rst && !clear && enable && (count == LAST_COUNT);

    always @(posedge clk) begin
        if (rst || clear)
            count <= 0;
        else if (enable) begin
            if (tick_1s)
                count <= 0;
            else
                count <= count + 1'b1;
        end
    end

endmodule
