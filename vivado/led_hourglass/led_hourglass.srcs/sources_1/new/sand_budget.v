`timescale 1ns / 1ps

// Cumulative neck-transfer target, updated with a fixed-rate TIME tick.
// Target after n ticks = floor(TOTAL_GRAINS*n / (seconds*UPDATES_PER_SECOND)).
// With LOOKAHEAD_UPDATES=L: clamp the target for tick n+L to TOTAL_GRAINS.
// Nonzero lookahead also computes its initial target immediately after start.
// The default rate is 30 Hz, separate from the countdown timer's 1 Hz tick.
// Do not use frame_done/start as a clock source: missed display frames must not
// slow logical time. Supply one-clock update_tick pulses only when !busy.
// enable gates NEW ticks; previously accepted work finishes after pause/expiry.
// Priority: rst/clear > start_event > pending arithmetic > enabled new tick.
module sand_budget #(
    parameter integer TOTAL_GRAINS=1400,
    parameter integer UPDATES_PER_SECOND=30,
    parameter integer COUNT_WIDTH=(TOTAL_GRAINS>0)?$clog2(TOTAL_GRAINS+1):1,
    parameter integer LOOKAHEAD_UPDATES=0
)(
    input wire clk,rst,
    input wire clear,start_event,enable,update_tick,
    input wire [15:0] set_seconds,
    output reg [COUNT_WIDTH-1:0] target_grains,
    output reg busy,
    output reg done
);
    // Parameters are nonnegative TOTAL_GRAINS and a positive update rate.
    localparam integer MAX_UPDATES=65535*UPDATES_PER_SECOND;
    localparam integer DURATION_WIDTH=$clog2(MAX_UPDATES+1);
    localparam integer PHASE_WIDTH=$clog2(MAX_UPDATES+TOTAL_GRAINS*(LOOKAHEAD_UPDATES+1)+1);
    reg [PHASE_WIDTH-1:0] phase;
    reg [DURATION_WIDTH-1:0] duration_updates,elapsed_updates;
    reg active;

    always @(posedge clk) begin
        if(rst||clear) begin
            target_grains<=0;busy<=0;done<=0;
            phase<=0;duration_updates<=0;elapsed_updates<=0;active<=0;
        end else if(start_event) begin
            duration_updates<=set_seconds*UPDATES_PER_SECOND;
            elapsed_updates<=0;
            // Advance only the departure target; default 0 preserves the API.
            if(set_seconds*UPDATES_PER_SECOND<LOOKAHEAD_UPDATES)
                phase<=TOTAL_GRAINS*set_seconds*UPDATES_PER_SECOND;
            else phase<=TOTAL_GRAINS*LOOKAHEAD_UPDATES;
            busy<=(LOOKAHEAD_UPDATES!=0)&&(set_seconds!=0);
            if(set_seconds==0) begin
                target_grains<=TOTAL_GRAINS;active<=0;done<=1;
            end else begin
                target_grains<=0;active<=1;done<=0;
            end
        end else if(active) begin
            if(busy) begin
                if(phase>=duration_updates && target_grains<TOTAL_GRAINS) begin
                    phase<=phase-duration_updates;
                    target_grains<=target_grains+1'b1;
                end else begin
                    busy<=0;
                    if(elapsed_updates==duration_updates) begin active<=0;done<=1;end
                end
            end else if(enable&&update_tick) begin
                phase<=phase+TOTAL_GRAINS;
                elapsed_updates<=elapsed_updates+1'b1;
                busy<=1;
            end
        end
    end
endmodule
