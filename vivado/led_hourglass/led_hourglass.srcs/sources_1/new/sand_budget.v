`timescale 1ns / 1ps

// Cumulative target number of grains allowed to cross the neck.
// After n accepted seconds: floor(TOTAL_GRAINS*n / captured_set_seconds).
// This module calculates a TARGET, not actual transport or final grain position.
// A valid tick starts a short subtraction loop; send ticks only when !busy.
// enable=0 blocks new ticks. Arithmetic for a previously accepted tick finishes,
// even if the timer has just stopped or paused. Physical crossing has its own gate.
// Priority: rst > clear > start_event > enabled work. A new start aborts old work.
module sand_budget #(
    parameter integer TOTAL_GRAINS=1400,
    parameter integer COUNT_WIDTH=(TOTAL_GRAINS>0)?$clog2(TOTAL_GRAINS+1):1
)(
    input wire clk,rst,
    input wire clear,start_event,enable,tick_1s,
    input wire [15:0] set_seconds,
    output reg [COUNT_WIDTH-1:0] target_grains,
    output reg busy,
    output reg done
);
    // Remainder < duration before a tick, then add TOTAL_GRAINS.
    localparam integer PHASE_WIDTH=$clog2(65536+TOTAL_GRAINS);
    reg [PHASE_WIDTH-1:0] phase;
    reg [15:0] duration,elapsed;
    reg active;

    always @(posedge clk) begin
        if(rst||clear) begin
            target_grains<=0;busy<=0;done<=0;
            phase<=0;duration<=0;elapsed<=0;active<=0;
        end else if(start_event) begin
            duration<=set_seconds;elapsed<=0;phase<=0;busy<=0;
            // Zero duration is immediate logical completion, not a divide by zero.
            if(set_seconds==0) begin
                target_grains<=TOTAL_GRAINS;active<=0;done<=1;
            end else begin
                target_grains<=0;active<=1;done<=0;
            end
        end else if(active) begin
            if(busy) begin
                if(phase>=duration && target_grains<TOTAL_GRAINS) begin
                    phase<=phase-duration;
                    target_grains<=target_grains+1'b1;
                end else begin
                    busy<=0;
                    if(elapsed==duration) begin active<=0;done<=1;end
                end
            end else if(enable&&tick_1s) begin
                phase<=phase+TOTAL_GRAINS;
                elapsed<=elapsed+1'b1;
                busy<=1;
            end
        end
    end
endmodule
