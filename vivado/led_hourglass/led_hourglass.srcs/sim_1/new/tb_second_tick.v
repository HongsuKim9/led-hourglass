`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/19 15:45:26
// Design Name: 
// Module Name: tb_second_tick
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module tb_second_tick;

    reg clk = 0;
    reg rst = 1;
    reg clear = 0;
    reg enable = 0;
    wire tick_1s;

    second_tick #(.CYCLES_PER_TICK(4)) dut (
        .clk(clk),
        .rst(rst),
        .clear(clear),
        .enable(enable),
        .tick_1s(tick_1s)
    );

    always #5 clk = ~clk;

    task step;
        input run_enable;
        input expected_tick;
        begin
            @(negedge clk);
            enable = run_enable;

            @(posedge clk);
            if (tick_1s !== expected_tick) begin
                $display("FAIL at %0t: tick=%b, expected=%b",
                         $time, tick_1s, expected_tick);
                $finish;
            end
        end
    endtask

    initial begin
        @(negedge clk);
        rst = 0;

        step(1, 0);  // 첫 번째 클록
        step(1, 0);  // 두 번째 클록
        step(0, 0);  // 일시정지
        step(0, 0);  // 일시정지 유지
        step(1, 0);  // 재개. 세 번째 클록
        step(1, 1);  // 네 번째 클록에서 tick 발생
        step(1, 0);  // 다시 첫 번째 클록

        $display("PASS: second_tick");
        $finish;
    end

endmodule
