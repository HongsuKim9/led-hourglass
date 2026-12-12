`timescale 1ns / 1ps

// One bit per sand cell: 1 = occupied, 0 = empty.
// Address = y * WIDTH + x. Only addresses 0 .. WIDTH*HEIGHT-1 are valid.
// One synchronous write port and one synchronous read port, sharing clk.
// No reset of the memory array: the controller must write every cell before use.
module sand_bram #(
    parameter integer WIDTH = 36,
    parameter integer HEIGHT = 128,
    parameter integer ADDR_WIDTH =
        (WIDTH*HEIGHT > 1) ? $clog2(WIDTH*HEIGHT) : 1
)(
    input  wire                  clk,
    input  wire                  write_en,
    input  wire [ADDR_WIDTH-1:0] write_addr,
    input  wire                  write_data,
    input  wire                  read_en,
    input  wire [ADDR_WIDTH-1:0] read_addr,
    output reg                   read_data
);

    (* ram_style = "block" *) reg memory [0:WIDTH*HEIGHT-1];

    always @(posedge clk) begin
        if (write_en)
            memory[write_addr] <= write_data;

        // read_data updates after the sampling edge; it holds when read_en = 0.
        // A simultaneous read/write of the same address returns the OLD value.
        if (read_en)
            read_data <= memory[read_addr];
    end

endmodule
