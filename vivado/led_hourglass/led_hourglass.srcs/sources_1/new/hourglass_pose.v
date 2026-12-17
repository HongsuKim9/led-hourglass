`timescale 1ns / 1ps
// Calibrated logical acceleration: az is the device long axis, ax screen right.
// No gyro fusion: low-pass accelerometer tilt, norm rejection and dwell only.
module hourglass_pose #(
    parameter integer CLOCK_HZ=12000000,LSB_PER_G=16384,
    parameter integer FILTER_SHIFT=3,DWELL_SAMPLES=20,
    parameter integer STALE_CYCLES=CLOCK_HZ/2
)(
    input wire clk,rst,sample_valid,
    input wire signed [15:0] ax,ay,az,
    output reg signed [9:0] gx,gy,
    output reg pose_valid,pause_req,flip_event,negative_end_up
);
    localparam integer CW=$clog2(STALE_CYCLES+1),DW=$clog2(DWELL_SAMPLES+1);
    reg [CW-1:0] age;
    reg [DW-1:0] dwell;
    reg initialized,baseline;
    reg signed [17:0] fx,fy,fz;
    wire signed [17:0] ix=ax,iy=ay,iz=az;
    wire [35:0] nx=fx*fx,ny=fy*fy,nz=fz*fz;
    wire [37:0] norm2={2'b0,nx}+{2'b0,ny}+{2'b0,nz};
    wire plausible=(norm2>=(LSB_PER_G*3/4)*(LSB_PER_G*3/4))&&
        (norm2<=(LSB_PER_G*5/4)*(LSB_PER_G*5/4));
    wire upright=({12'b0,nz}*1000 >= {12'b0,norm2}*413);
    wire sideways=({12'b0,nz}*1000 < {12'b0,norm2}*179);
    function signed [9:0] scale;
        input signed [17:0] value;
        reg signed [17:0] reduced;
        begin
            // QMI8658 +/-2g: 16384 LSB/g -> 256 grid units/g.
            reduced=value>>>6;
            if(reduced>511)scale=511;else if(reduced< -511)scale=-511;else scale=reduced;
        end
    endfunction
    always @(posedge clk)begin
        if(rst)begin
            fx<=0;fy<=0;fz<=0;initialized<=0;baseline<=0;age<=0;dwell<=0;
            gx<=0;gy<=0;pose_valid<=0;pause_req<=1;flip_event<=0;negative_end_up<=0;
        end else begin
            flip_event<=0;
            if(sample_valid)begin
                age<=0;
                if(!initialized)begin fx<=ix;fy<=iy;fz<=iz;initialized<=1;end
                else begin
                    fx<=fx+((ix-fx)>>>FILTER_SHIFT);
                    fy<=fy+((iy-fy)>>>FILTER_SHIFT);
                    fz<=fz+((iz-fz)>>>FILTER_SHIFT);
                end
                gx<=scale(fx);gy<=scale(fz);
                if(initialized&&plausible)begin
                    pose_valid<=baseline;
                    if(sideways)pause_req<=1;
                    else if(upright)pause_req<=0;
                    if(upright&&(!baseline||(fz[17]!=negative_end_up)))begin
                        if(dwell==DWELL_SAMPLES-1)begin
                            if(baseline)flip_event<=1;
                            negative_end_up<=fz[17];baseline<=1;dwell<=0;
                        end else dwell<=dwell+1'b1;
                    end else dwell<=0;
                end else begin pose_valid<=0;pause_req<=1;dwell<=0;end
            end else if(age<STALE_CYCLES)begin
                age<=age+1'b1;
                if(age==STALE_CYCLES-1)begin pose_valid<=0;pause_req<=1;dwell<=0;end
            end
        end
    end
endmodule
