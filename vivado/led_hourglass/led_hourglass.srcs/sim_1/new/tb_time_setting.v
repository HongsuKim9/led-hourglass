`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/24 21:19:58
// Design Name: 
// Module Name: tb_time_setting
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

module tb_time_setting;

    reg clk = 0;
    reg rst = 1;
    reg enable = 0;
    reg next_event = 0;

    wire [15:0] set_seconds;

    time_setting dut (
        .clk(clk),
        .rst(rst),
        .enable(enable),
        .next_event(next_event),
        .set_seconds(set_seconds)
    );

    always #5 clk = ~clk;

    task step;
        input allow_change;
        input button_event;
        input [15:0] expected_seconds;
        begin
            @(negedge clk);
            enable     = allow_change;
            next_event = button_event;

            @(posedge clk);
            #1;

            if (set_seconds !== expected_seconds) begin
                $display(
                    "FAIL at %0t: seconds=%0d, expected=%0d",
                    $time, set_seconds, expected_seconds
                );
                $finish;
            end
        end
    endtask

    initial begin
        // step(변경 허용, 버튼 이벤트, 예상 설정 시간)

        step(0, 0, 300);  // 리셋하면 기본 5분
        rst = 0;

        step(1, 0, 300);  // 버튼을 누르지 않으면 유지

        step(1, 1, 60);   // 5분 → 1분
        step(1, 0, 60);   // 버튼 펄스 종료

        step(1, 1, 180);  // 1분 → 3분
        step(1, 0, 180);

        step(1, 1, 300);  // 3분 → 5분
        step(1, 0, 300);

        step(0, 1, 300);  // 변경 금지 중 버튼을 눌러도 유지
        step(0, 0, 300);  // 버튼 펄스 종료
        step(1, 0, 300);  // 허용해도 이전 입력을 나중에 처리하지 않음

        step(1, 1, 60);   // 새 버튼 이벤트는 정상 처리
        step(1, 0, 60);

        // 사용 도중 리셋해도 기본값으로 돌아오는지 확인
        @(negedge clk);
        rst = 1;

        step(0, 0, 300);

        $display("PASS: time_setting");
        $finish;
    end

endmodule
