`timescale 1ns / 1ps

// Signed gravity components in panel coordinates: +x right, +y down.
// The intended scale is 256 units per g; conversion from the IMU comes later.
// Outputs are UNSIGNED, so the magnitude of -512 can be represented as 512.
// This module does not filter, normalize or select a sand destination yet.
module gravity_vector (
    input  wire signed [9:0] gx,
    input  wire signed [9:0] gy,
    output wire        [9:0] abs_gx,
    output wire        [9:0] abs_gy
);
    assign abs_gx = (gx < 10'sd0) ? -gx : gx;
    assign abs_gy = (gy < 10'sd0) ? -gy : gy;
endmodule
