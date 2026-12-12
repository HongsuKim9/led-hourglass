`timescale 1ns / 1ps

module hourglass_buttons #(
    parameter integer CYCLES_PER_TICK = 12_000_000,
    parameter integer DEBOUNCE_CYCLES = 120_000
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        setting_button,
    input  wire        flip_event,
    input  wire        pause_req,
    input  wire        animation_done,
    output wire [15:0] set_seconds,
    output wire [15:0] remaining_seconds,
    output wire [1:0]  state
);

    // A debounced button press becomes the existing time-setting event.
    wire next_event;

    button_input #(
        .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)
    ) u_button_input (
        .clk(clk),
        .rst(rst),
        .button_in(setting_button),
        .button_level(),
        .press_event(next_event)
    );

    hourglass_control #(
        .CYCLES_PER_TICK(CYCLES_PER_TICK)
    ) u_hourglass_control (
        .clk(clk),
        .rst(rst),
        .next_event(next_event),
        .flip_event(flip_event),
        .pause_req(pause_req),
        .animation_done(animation_done),
        .set_seconds(set_seconds),
        .remaining_seconds(remaining_seconds),
        .state(state)
    );

endmodule
