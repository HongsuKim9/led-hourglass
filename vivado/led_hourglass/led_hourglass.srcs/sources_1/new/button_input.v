`timescale 1ns / 1ps

module button_input #(
    parameter integer DEBOUNCE_CYCLES = 120_000
)(
    input  wire clk,
    input  wire rst,
    input  wire button_in,
    output reg  button_level,
    output reg  press_event
);

    localparam integer COUNT_WIDTH =
        (DEBOUNCE_CYCLES > 1) ? $clog2(DEBOUNCE_CYCLES) : 1;
    localparam [COUNT_WIDTH-1:0] LAST_COUNT = DEBOUNCE_CYCLES - 1;

    // Synchronize the external button signal to clk.
    (* ASYNC_REG = "TRUE" *) reg button_meta;
    (* ASYNC_REG = "TRUE" *) reg button_sync;
    reg [COUNT_WIDTH-1:0] stable_count;

    always @(posedge clk) begin
        if (rst) begin
            button_meta <= 1'b0;
            button_sync <= 1'b0;
        end
        else begin
            button_meta <= button_in;
            button_sync <= button_meta;
        end
    end

    // Accept a change only after consecutive stable samples.
    // button_in = 1 means pressed. Release is debounced as well.
    always @(posedge clk) begin
        if (rst) begin
            stable_count <= 0;
            button_level <= 1'b0;
            press_event <= 1'b0;
        end
        else begin
            press_event <= 1'b0;

            if (button_sync == button_level) begin
                stable_count <= 0;
            end
            else if (stable_count == LAST_COUNT) begin
                stable_count <= 0;
                button_level <= button_sync;
                if (button_sync)
                    press_event <= 1'b1;
            end
            else begin
                stable_count <= stable_count + 1'b1;
            end
        end
    end

endmodule
