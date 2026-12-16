`timescale 1ns / 1ps

// Dedicated timebase for the cumulative sand quota. All logic uses clk;
// update_tick is a clock enable, never a new clock.
// At 12 MHz, 400000 cycles/update and 30 updates/second describe the same time.
// Keep the period longer than the worst budget calculation (including settle).
module sand_budget_clock #(
    parameter integer CYCLES_PER_UPDATE = 400_000,
    parameter integer UPDATES_PER_SECOND = 30,
    parameter integer TOTAL_GRAINS = 1400,
    parameter integer COUNT_WIDTH = (TOTAL_GRAINS > 0) ? $clog2(TOTAL_GRAINS+1) : 1
)(
    input wire clk, rst,
    input wire clear, start_event, enable,
    input wire [15:0] set_seconds,
    output wire [COUNT_WIDTH-1:0] target_grains,
    output wire busy, done,
    output wire update_tick
);
    reg active;
    wire counter_clear;
    wire counter_enable;

    // clear is explicit cancellation, NOT the timer's IDLE counter clear.
    assign counter_clear = clear || start_event;
    assign counter_enable = active && enable && !done;

    always @(posedge clk) begin
        if (rst || clear)
            active <= 1'b0;
        else if (start_event)
            active <= (set_seconds != 0);
        else if (done)
            active <= 1'b0;
    end

    second_tick #(
        .CYCLES_PER_TICK(CYCLES_PER_UPDATE)
    ) u_update_tick (
        .clk(clk), .rst(rst),
        .clear(counter_clear), .enable(counter_enable),
        .tick_1s(update_tick)
    );

    sand_budget #(
        .TOTAL_GRAINS(TOTAL_GRAINS),
        .UPDATES_PER_SECOND(UPDATES_PER_SECOND),
        .COUNT_WIDTH(COUNT_WIDTH)
    ) u_budget (
        .clk(clk), .rst(rst), .clear(clear),
        .start_event(start_event), .enable(counter_enable),
        .update_tick(update_tick), .set_seconds(set_seconds),
        .target_grains(target_grains), .busy(busy), .done(done)
    );
endmodule
