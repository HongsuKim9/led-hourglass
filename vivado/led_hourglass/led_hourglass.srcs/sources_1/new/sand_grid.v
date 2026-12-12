`timescale 1ns / 1ps

module sand_grid #(
    parameter integer WIDTH = 8,
    parameter integer HEIGHT = 32
)(
    input  wire                      clk,
    input  wire                      rst,
    input  wire                      load_event,
    input  wire [WIDTH*HEIGHT-1:0]    load_data,
    input  wire                      step_event,
    output reg  [WIDTH*HEIGHT-1:0]    sand,
    output reg                       busy,
    output reg                       frame_done
);

    localparam integer CELL_COUNT = WIDTH * HEIGHT;
    localparam integer INDEX_WIDTH =
        (CELL_COUNT > 1) ? $clog2(CELL_COUNT) : 1;

    reg [INDEX_WIDTH-1:0] cursor;
    reg prefer_right;
    integer destination;

    // Bit y*WIDTH+x represents one cell. y increases downward.
    // Choose a vacant cell in the row immediately below the current cell.
    always @(*) begin
        destination = cursor;

        if (cursor < CELL_COUNT - WIDTH) begin
            if (!sand[cursor + WIDTH]) begin
                destination = cursor + WIDTH;
            end
            else if (prefer_right) begin
                if ((cursor % WIDTH < WIDTH - 1) &&
                    !sand[cursor + WIDTH + 1])
                    destination = cursor + WIDTH + 1;
                else if ((cursor % WIDTH > 0) &&
                         !sand[cursor + WIDTH - 1])
                    destination = cursor + WIDTH - 1;
            end
            else begin
                if ((cursor % WIDTH > 0) &&
                    !sand[cursor + WIDTH - 1])
                    destination = cursor + WIDTH - 1;
                else if ((cursor % WIDTH < WIDTH - 1) &&
                         !sand[cursor + WIDTH + 1])
                    destination = cursor + WIDTH + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            sand <= {CELL_COUNT{1'b0}};
            cursor <= 0;
            prefer_right <= 1'b0;
            busy <= 1'b0;
            frame_done <= 1'b0;
        end
        else begin
            frame_done <= 1'b0;

            // Loading a new pattern also cancels a scan in progress.
            if (load_event) begin
                sand <= load_data;
                cursor <= 0;
                prefer_right <= 1'b0;
                busy <= 1'b0;
            end
            else if (busy) begin
                if (sand[cursor] && destination != cursor) begin
                    sand[cursor] <= 1'b0;
                    sand[destination] <= 1'b1;
                end

                // Bottom-to-top order prevents moving a grain twice per frame.
                if (cursor == 0) begin
                    busy <= 1'b0;
                    frame_done <= 1'b1;
                end
                else begin
                    cursor <= cursor - 1'b1;
                end
            end
            else if (step_event) begin
                cursor <= CELL_COUNT - 1;
                prefer_right <= !prefer_right;
                busy <= 1'b1;
            end
        end
    end

endmodule
