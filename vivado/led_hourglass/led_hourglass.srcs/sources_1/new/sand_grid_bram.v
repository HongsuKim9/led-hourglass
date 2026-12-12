`timescale 1ns / 1ps

// Downward-only sand simulation, with optional fixed vessel walls.
// Tilt and timer gating come later.
// External edits and reads are accepted only while busy = 0.
// edit_en has priority over step_event. read_data is synchronous (see sand_bram).
// Reset aborts a frame and starts a one-cell-per-clock clear; wait for !busy.
module sand_grid_bram #(
    parameter integer WIDTH = 36,
    parameter integer HEIGHT = 128,
    parameter integer VESSEL_WALLS = 0,
    parameter integer ADDR_WIDTH = (WIDTH*HEIGHT > 1) ? $clog2(WIDTH*HEIGHT) : 1
)(
    input wire clk, rst,
    input wire step_event,
    input wire edit_en,
    input wire [ADDR_WIDTH-1:0] edit_addr,
    input wire edit_data,
    input wire read_en,
    input wire [ADDR_WIDTH-1:0] read_addr,
    output wire read_data,
    output reg read_wall,
    output wire busy,
    output reg frame_done
);
    localparam integer CELL_COUNT = WIDTH*HEIGHT;
    localparam integer COLUMN_WIDTH = (WIDTH > 1) ? $clog2(WIDTH) : 1;
    localparam [3:0] CLEAR=0, IDLE=1, CELL_REQ=2, CELL_WAIT=3,
        DOWN_REQ=4, DOWN_WAIT=5, FIRST_DIAG=6, SECOND_DIAG=7,
        DIAG_REQ=8, DIAG_WAIT=9, ERASE=10, PLACE=11, NEXT_CELL=12;

    reg [3:0] state;
    reg [ADDR_WIDTH-1:0] cursor, destination, clear_addr;
    reg [COLUMN_WIDTH-1:0] column;
    reg prefer_right, second_diagonal;
    reg ram_write_en, ram_write_data, ram_read_en;
    reg [ADDR_WIDTH-1:0] ram_write_addr, ram_read_addr;
    wire write_is_wall, read_is_wall;
    assign busy = rst || (state != IDLE);

    generate
        if (VESSEL_WALLS) begin : vessel
            hourglass_mask #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.ADDR_WIDTH(ADDR_WIDTH)) write_mask (
                .cell_addr(ram_write_addr),.is_wall(write_is_wall)
            );
            hourglass_mask #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.ADDR_WIDTH(ADDR_WIDTH)) read_mask (
                .cell_addr(ram_read_addr),.is_wall(read_is_wall)
            );
        end else begin : rectangle
            assign write_is_wall=1'b0;
            assign read_is_wall=1'b0;
        end
    endgenerate

    // Wall status travels with synchronous read_data and holds when not reading.
    always @(posedge clk) begin
        if (rst) read_wall<=0;
        else if (ram_read_en) read_wall<=read_is_wall;
    end

    sand_bram #(.WIDTH(WIDTH), .HEIGHT(HEIGHT), .ADDR_WIDTH(ADDR_WIDTH)) memory (
        .clk(clk), .write_en(ram_write_en && (!ram_write_data || !write_is_wall)), .write_addr(ram_write_addr),
        .write_data(ram_write_data), .read_en(ram_read_en),
        .read_addr(ram_read_addr), .read_data(read_data)
    );

    // Route the memory ports. Only this block drives the RAM control signals.
    always @(*) begin
        ram_write_en=0; ram_write_addr=0; ram_write_data=0;
        ram_read_en=0; ram_read_addr=0;
        if (!rst) begin
            case (state)
                CLEAR: begin
                    ram_write_en=1; ram_write_addr=clear_addr;
                end
                IDLE: begin
                    ram_write_en=edit_en; ram_write_addr=edit_addr;
                    ram_write_data=edit_data;
                    ram_read_en=read_en; ram_read_addr=read_addr;
                end
                CELL_REQ: begin ram_read_en=1; ram_read_addr=cursor; end
                DOWN_REQ: begin ram_read_en=1; ram_read_addr=cursor+WIDTH; end
                DIAG_REQ: begin ram_read_en=1; ram_read_addr=destination; end
                ERASE: begin ram_write_en=1; ram_write_addr=cursor; end
                PLACE: begin
                    ram_write_en=1; ram_write_addr=destination; ram_write_data=1;
                end
                default: begin end
            endcase
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            state<=CLEAR; clear_addr<=0; cursor<=0; column<=0;
            destination<=0; prefer_right<=0; second_diagonal<=0; frame_done<=0;
        end else begin
            frame_done<=0;
            case (state)
                CLEAR: begin
                    if (clear_addr == CELL_COUNT-1) state<=IDLE;
                    else clear_addr<=clear_addr+1'b1;
                end
                IDLE: if (step_event && !edit_en) begin
                    cursor<=CELL_COUNT-1; column<=WIDTH-1;
                    prefer_right<=!prefer_right; state<=CELL_REQ;
                end
                CELL_REQ: state<=CELL_WAIT;
                CELL_WAIT: begin
                    if (read_data && !read_wall && cursor < CELL_COUNT-WIDTH) state<=DOWN_REQ;
                    else state<=NEXT_CELL;
                end
                DOWN_REQ: state<=DOWN_WAIT;
                DOWN_WAIT: begin
                    if (!read_data && !read_wall) begin destination<=cursor+WIDTH; state<=ERASE; end
                    else state<=FIRST_DIAG;
                end
                FIRST_DIAG: begin
                    if ((prefer_right && column < WIDTH-1) || (!prefer_right && column > 0)) begin
                        if (prefer_right) destination<=cursor+WIDTH+1;
                        else destination<=cursor+WIDTH-1;
                        second_diagonal<=0; state<=DIAG_REQ;
                    end else state<=SECOND_DIAG;
                end
                SECOND_DIAG: begin
                    if ((prefer_right && column > 0) || (!prefer_right && column < WIDTH-1)) begin
                        if (prefer_right) destination<=cursor+WIDTH-1;
                        else destination<=cursor+WIDTH+1;
                        second_diagonal<=1; state<=DIAG_REQ;
                    end else state<=NEXT_CELL;
                end
                DIAG_REQ: state<=DIAG_WAIT;
                DIAG_WAIT: begin
                    if (!read_data && !read_wall) state<=ERASE;
                    else if (!second_diagonal) state<=SECOND_DIAG;
                    else state<=NEXT_CELL;
                end
                ERASE: state<=PLACE;
                PLACE: state<=NEXT_CELL;
                NEXT_CELL: begin
                    if (cursor == 0) begin state<=IDLE; frame_done<=1; end
                    else begin
                        cursor<=cursor-1'b1;
                        if (column == 0) column<=WIDTH-1;
                        else column<=column-1'b1;
                        state<=CELL_REQ;
                    end
                end
                default: begin state<=CLEAR; clear_addr<=0; end
            endcase
        end
    end
endmodule
