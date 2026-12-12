`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/24 21:16:51
// Design Name: 
// Module Name: time_setting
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


module time_setting (
    input  wire        clk,
    input  wire        rst,
    input  wire        enable,
    input  wire        next_event,

    output reg  [15:0] set_seconds
);

    always @(posedge clk) begin
        if (rst) begin
            set_seconds <= 16'd300;
        end
        else if (enable && next_event) begin
            case (set_seconds)
                16'd60:  set_seconds <= 16'd180;
                16'd180: set_seconds <= 16'd300;
                16'd300: set_seconds <= 16'd60;
                default: set_seconds <= 16'd300;
            endcase
        end
    end

endmodule
