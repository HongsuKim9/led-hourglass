`timescale 1ns / 1ps

module tb_sand_grid;

    localparam WIDTH = 4;
    localparam HEIGHT = 6;
    localparam CELL_COUNT = WIDTH * HEIGHT;

    reg clk = 0;
    reg rst = 1;
    reg load_event = 0;
    reg [CELL_COUNT-1:0] load_data = 0;
    reg step_event = 0;
    wire [CELL_COUNT-1:0] sand;
    wire busy;
    wire frame_done;
    reg [CELL_COUNT-1:0] pattern;
    reg [CELL_COUNT-1:0] expected;
    reg [CELL_COUNT-1:0] settled;
    integer cell_index;

    sand_grid #(.WIDTH(WIDTH), .HEIGHT(HEIGHT)) dut (
        .clk(clk),
        .rst(rst),
        .load_event(load_event),
        .load_data(load_data),
        .step_event(step_event),
        .sand(sand),
        .busy(busy),
        .frame_done(frame_done)
    );

    always #5 clk = ~clk;

    function integer count_grains;
        input [CELL_COUNT-1:0] cells;
        integer i;
        begin
            count_grains = 0;
            for (i = 0; i < CELL_COUNT; i = i + 1)
                count_grains = count_grains + cells[i];
        end
    endfunction

    task load_pattern;
        input [CELL_COUNT-1:0] cells;
        begin
            @(negedge clk);
            load_data = cells;
            load_event = 1;
            @(posedge clk);
            #1;
            if (sand !== cells || busy !== 0 || frame_done !== 0)
                $fatal(1, "Pattern load failed");
            @(negedge clk);
            load_event = 0;
        end
    endtask

    task run_frame;
        integer before_count;
        integer i;
        begin
            before_count = count_grains(sand);
            @(negedge clk);
            step_event = 1;
            @(posedge clk);
            #1;
            if (busy !== 1 || frame_done !== 0)
                $fatal(1, "Frame did not start");
            @(negedge clk);
            step_event = 0;

            for (i = 0; i < CELL_COUNT; i = i + 1) begin
                @(posedge clk);
                #1;
                if (count_grains(sand) !== before_count)
                    $fatal(1, "Grain count changed during scan");
                if (i < CELL_COUNT - 1 && (busy !== 1 || frame_done !== 0))
                    $fatal(1, "Frame ended early");
            end
            if (busy !== 0 || frame_done !== 1)
                $fatal(1, "Frame completion failed");

            @(posedge clk);
            #1;
            if (frame_done !== 0)
                $fatal(1, "frame_done exceeded one clock");
        end
    endtask

    task check_grid;
        input [CELL_COUNT-1:0] cells;
        begin
            if (sand !== cells) begin
                $display("Actual=%b expected=%b", sand, cells);
                $fatal(1, "Unexpected sand position");
            end
        end
    endtask

    initial begin
        repeat (2) @(posedge clk);
        #1;
        check_grid(0);
        @(negedge clk);
        rst = 0;

        run_frame;
        check_grid(0);

        // A grain advances exactly one row per frame.
        pattern = 0;
        pattern[6] = 1;
        load_pattern(pattern);
        run_frame;
        expected = 0;
        expected[10] = 1;
        check_grid(expected);

        // Bottom-row grains remain inside the grid.
        pattern = 0;
        pattern[22] = 1;
        load_pattern(pattern);
        run_frame;
        check_grid(pattern);

        // A blocked grain moves diagonally. First scan prefers right.
        pattern = 0;
        pattern[17] = 1;
        pattern[21] = 1;
        load_pattern(pattern);
        run_frame;
        expected = 0;
        expected[21] = 1;
        expected[22] = 1;
        check_grid(expected);

        // Left and right borders must not wrap into adjacent rows.
        pattern = 0;
        pattern[16] = 1;
        pattern[20] = 1;
        load_pattern(pattern);
        run_frame;
        expected = 0;
        expected[20] = 1;
        expected[21] = 1;
        check_grid(expected);

        pattern = 0;
        pattern[19] = 1;
        pattern[23] = 1;
        load_pattern(pattern);
        run_frame;
        expected = 0;
        expected[22] = 1;
        expected[23] = 1;
        check_grid(expected);

        // A grain stays put when every possible destination is occupied.
        pattern = 0;
        pattern[17] = 1;
        pattern[23:20] = 4'b1111;
        load_pattern(pattern);
        run_frame;
        check_grid(pattern);

        // Multiple grains settle without changing their total count.
        pattern = 0;
        for (cell_index = 0; cell_index < WIDTH * 2; cell_index = cell_index + 1)
            pattern[cell_index] = 1;
        load_pattern(pattern);
        repeat (30) run_frame;
        settled = sand;
        repeat (3) begin
            run_frame;
            check_grid(settled);
        end

        // Loading during a scan cleanly replaces the old pattern.
        @(negedge clk);
        step_event = 1;
        @(negedge clk);
        step_event = 0;
        repeat (3) @(posedge clk);
        pattern = 0;
        pattern[1] = 1;
        load_pattern(pattern);
        repeat (3) @(posedge clk);
        #1;
        check_grid(pattern);
        if (busy !== 0 || frame_done !== 0)
            $fatal(1, "Old scan continued after load");

        @(negedge clk);
        rst = 1;
        @(posedge clk);
        #1;
        check_grid(0);
        if (busy !== 0 || frame_done !== 0)
            $fatal(1, "Reset failed");

        $display("PASS: sand_grid");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "sand_grid timeout");
    end

endmodule
