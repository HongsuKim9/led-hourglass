`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/09 19:30:53
// Design Name: 
// Module Name: tb_timer_core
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

module tb_timer_core;

    localparam IDLE      = 2'b00;
    localparam RUNNING   = 2'b01;
    localparam PAUSED    = 2'b10;
    localparam RESETTING = 2'b11;

    reg clk = 0;
    reg rst = 1;
    reg tick_1s = 0;
    reg [15:0] set_seconds = 16'd5;
    reg flip_event = 0;
    reg pause_req = 0;
    reg animation_done = 0;

    wire [15:0] remaining_seconds;
    wire [1:0] state;

    timer_core dut (
        .clk(clk),
        .rst(rst),
        .tick_1s(tick_1s),
        .set_seconds(set_seconds),
        .flip_event(flip_event),
        .pause_req(pause_req),
        .animation_done(animation_done),
        .remaining_seconds(remaining_seconds),
        .state(state)
    );

    always #5 clk = ~clk;

    // 한 클록 동안 입력을 넣고, 갱신된 출력과 예상값을 비교한다.
    task step;
        input flip, pause, tick, anim_done;
        input [1:0] expected_state;
        input [15:0] expected_seconds;
        begin
            @(negedge clk);
            flip_event     = flip;
            pause_req      = pause;
            tick_1s        = tick;
            animation_done = anim_done;

            @(posedge clk);
            #1;

            if (state !== expected_state ||
                remaining_seconds !== expected_seconds) begin
                $display("FAIL at %0t: state=%b seconds=%0d, expected %b and %0d",
                         $time, state, remaining_seconds,
                         expected_state, expected_seconds);
                $finish;
            end
        end
    endtask

    initial begin
        // step(뒤집기, 정지 요청, 1초 경과, 애니메이션 완료, 예상 상태, 예상 시간)
        step(0, 0, 0, 0, IDLE,      0);  // 리셋 확인
        rst = 0;

        step(1, 0, 0, 0, RUNNING,   5);  // 뒤집어서 시작
        step(0, 0, 1, 0, RUNNING,   4);  // 1초 감소
        step(0, 1, 1, 0, PAUSED,    4);  // 정지와 tick이 겹쳐도 유지
        step(0, 1, 1, 0, PAUSED,    4);  // 눕혀 둔 동안 유지
        step(0, 0, 0, 0, RUNNING,   4);  // 세우면 재개
        step(0, 0, 1, 0, RUNNING,   3);  // 재개 후 다시 감소

        step(1, 0, 1, 0, RESETTING, 0);  // 진행 중 뒤집으면 즉시 0
        step(0, 0, 0, 0, RESETTING, 0);  // 애니메이션 대기
        step(1, 0, 0, 0, RESETTING, 0);  // 이 상태에서 뒤집기는 무시
        step(0, 0, 0, 1, IDLE,      0);  // 애니메이션 완료

        step(1, 0, 0, 0, RUNNING,   5);
        step(0, 1, 0, 0, PAUSED,    5);
        step(1, 1, 0, 0, RESETTING, 0);  // 정지 중 뒤집어도 즉시 0
        step(0, 0, 0, 1, IDLE,      0);

        step(1, 0, 0, 0, RUNNING,   5);
        step(0, 0, 1, 0, RUNNING,   4);
        step(0, 0, 1, 0, RUNNING,   3);
        step(0, 0, 1, 0, RUNNING,   2);
        step(0, 0, 1, 0, RUNNING,   1);
        step(0, 0, 1, 0, RUNNING,   0);  // 마지막 tick에서 1 → 0
        step(0, 0, 1, 0, IDLE,      0);  // 다음 클록에서 IDLE, 0 유지

        $display("PASS: timer_core");
        $finish;
    end

endmodule