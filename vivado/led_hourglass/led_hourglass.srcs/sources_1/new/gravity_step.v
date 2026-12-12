`timescale 1ns / 1ps

// Convert a gravity vector into preferred per-update cell offsets.
// 256 units means one cell per update; 64 means one cell per four updates.
// update_event is a one-clock request, NOT a clock. Outputs pulse for one clock.
// Components above +/-256 are saturated. Direction reversals clear that axis's
// fractional remainder. Small changes with the same sign preserve the remainder.
// This is a visual motion scheduler, not an acceleration/velocity simulation.
// Wall/collision handling and the sand scan order are implemented separately.
module gravity_step (
    input wire clk,
    input wire rst,
    input wire update_event,
    input wire signed [9:0] gx,
    input wire signed [9:0] gy,
    output reg signed [1:0] move_x,
    output reg signed [1:0] move_y,
    output reg move_valid
);
    wire [9:0] abs_gx,abs_gy;
    gravity_vector magnitudes (
        .gx(gx),.gy(gy),.abs_gx(abs_gx),.abs_gy(abs_gy)
    );

    wire [8:0] strength_x=(abs_gx>10'd256)?9'd256:abs_gx[8:0];
    wire [8:0] strength_y=(abs_gy>10'd256)?9'd256:abs_gy[8:0];
    reg [7:0] phase_x,phase_y;
    reg sign_x,sign_y;
    wire [7:0] base_x=(strength_x==0 || gx[9]!=sign_x)?8'd0:phase_x;
    wire [7:0] base_y=(strength_y==0 || gy[9]!=sign_y)?8'd0:phase_y;
    wire [8:0] sum_x={1'b0,base_x}+strength_x;
    wire [8:0] sum_y={1'b0,base_y}+strength_y;

    always @(posedge clk) begin
        if(rst) begin
            phase_x<=0;phase_y<=0;sign_x<=0;sign_y<=0;
            move_x<=0;move_y<=0;move_valid<=0;
        end else begin
            move_x<=0;move_y<=0;move_valid<=0;
            if(update_event) begin
                // Bit 8 indicates reaching 256. Bits 7:0 keep the remainder.
                phase_x<=sum_x[7:0];phase_y<=sum_y[7:0];
                sign_x<=gx[9];sign_y<=gy[9];
                move_x<=sum_x[8]?(gx[9]?-2'sd1:2'sd1):2'sd0;
                move_y<=sum_y[8]?(gy[9]?-2'sd1:2'sd1):2'sd0;
                move_valid<=1;
            end
        end
    end
endmodule
