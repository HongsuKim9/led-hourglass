`timescale 1ns / 1ps

module tb_sand_bram;
    localparam integer CELL_COUNT = 36*128;
    localparam integer ADDR_WIDTH = $clog2(CELL_COUNT);
    reg clk = 0;
    always #5 clk = !clk;

    reg write_en = 0;
    reg [ADDR_WIDTH-1:0] write_addr = 0;
    reg write_data = 0;
    reg read_en = 0;
    reg [ADDR_WIDTH-1:0] read_addr = 0;
    wire read_data;
    integer i;

    sand_bram dut (
        .clk(clk), .write_en(write_en), .write_addr(write_addr),
        .write_data(write_data), .read_en(read_en),
        .read_addr(read_addr), .read_data(read_data)
    );

    task step;
        input wr;
        input [ADDR_WIDTH-1:0] wa;
        input wd;
        input rd;
        input [ADDR_WIDTH-1:0] ra;
        input expected;
        begin
            @(negedge clk);
            write_en = wr;
            write_addr = wa;
            write_data = wd;
            read_en = rd;
            read_addr = ra;
            @(posedge clk);
            #1;
            if (read_data !== expected)
                $fatal(1, "read address %0d: expected %b, got %b", ra, expected, read_data);
        end
    endtask

    initial begin
        // Initialize every cell explicitly. Power-up contents are not assumed.
        for (i = 0; i < CELL_COUNT; i = i+1) begin
            @(negedge clk);
            write_en = 1;
            write_addr = i;
            write_data = (i % 3 == 0);
            @(posedge clk);
            #1;
        end
        @(negedge clk);
        write_en = 0;

        // Exhaustively check the stored pattern, including both end addresses.
        for (i = 0; i < CELL_COUNT; i = i+1)
            step(0, 0, 0, 1, i, (i % 3 == 0));

        step(1, 0, 0, 1, 1, 0); // Write and read DIFFERENT addresses together.
        step(0, 0, 0, 1, 0, 0); // Confirm overwrite at first address.
        step(1, CELL_COUNT-1, 1, 0, 0, 0); // Read disabled: output holds.
        step(0, 0, 0, 1, CELL_COUNT-1, 1);
        step(0, 0, 0, 0, 1, 1); // Disabled read holds despite address change.
        step(1, 0, 1, 1, 0, 0); // Same address: read returns OLD 0.
        step(0, 0, 0, 1, 0, 1); // Next read sees NEW 1.
        step(1, 0, 0, 1, 0, 1); // Same address: old 1, new 0.
        step(0, 0, 0, 1, 0, 0);

        // Moving one grain takes two writes with this single write port.
        step(1, 36, 0, 0, 0, 0);
        step(1, 0, 1, 0, 0, 0);
        step(1, 0, 0, 0, 0, 0);
        step(1, 36, 1, 0, 0, 0);
        step(0, 0, 0, 1, 0, 0);
        step(0, 0, 0, 1, 36, 1);
        $display("PASS: 4608-cell RAM, exhaustive readback, overwrite, enables, read-first collision and two-write move");
        $finish;
    end

    initial begin
        #200000;
        $fatal(1, "Simulation timeout");
    end
endmodule
