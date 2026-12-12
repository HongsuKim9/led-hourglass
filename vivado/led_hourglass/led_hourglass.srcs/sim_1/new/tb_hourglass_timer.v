`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/20 19:30:50
// Design Name: 
// Module Name: tb_hourglass_timer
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

module tb_hourglass_timer;

    localparam IDLE      = 2'b00;
    localparam RUNNING   = 2'b01;
    localparam PAUSED    = 2'b10;
    localparam RESETTING = 2'b11;

    reg clk = 0;
    reg rst = 1;

    reg [15:0] set_seconds = 16'd5;
    reg flip_event = 0;
    reg pause_req = 0;
    reg animation_done = 0;

    wire [15:0] remaining_seconds;
    wire [1:0] state;

    // 시험에서는 4클록을 1초로 취급한다.
    hourglass_timer #(
        .CYCLES_PER_TICK(4)
    ) dut (
        .clk(clk),
        .rst(rst),
        .set_seconds(set_seconds),
        .flip_event(flip_event),
        .pause_req(pause_req),
        .animation_done(animation_done),
        .remaining_seconds(remaining_seconds),
        .state(state)
    );

    always #5 clk = ~clk;

    task step;
        input flip;
        input pause;
        input anim_done;
        input [1:0] expected_state;
        input [15:0] expected_seconds;
        begin
            @(negedge clk);
            flip_event     = flip;
            pause_req      = pause;
            animation_done = anim_done;

            @(posedge clk);
            #1;

            if (state !== expected_state ||
                remaining_seconds !== expected_seconds) begin
                $display(
                    "FAIL at %0t: state=%b seconds=%0d, expected %b and %0d",
                    $time, state, remaining_seconds,
                    expected_state, expected_seconds
                );
                $finish;
            end
        end
    endtask

    initial begin
        // step(뒤집기, 정지 요청, 애니메이션 완료, 예상 상태, 예상 시간)

        step(0, 0, 0, IDLE, 0);
        rst = 0;

        // 5초로 시작하고 2클록만 센다.
        step(1, 0, 0, RUNNING, 5);
        step(0, 0, 0, RUNNING, 5);
        step(0, 0, 0, RUNNING, 5);

        // 카운터가 2까지 센 상태에서 일시정지한다.
        step(0, 1, 0, PAUSED, 5);
        repeat (3)
            step(0, 1, 0, PAUSED, 5);

        // 재개한 뒤 나머지 2클록을 세면 1초 감소한다.
        step(0, 0, 0, RUNNING, 5);
        step(0, 0, 0, RUNNING, 5);
        step(0, 0, 0, RUNNING, 4);

        // 다음 1초의 중간에 뒤집어서 취소한다.
        step(0, 0, 0, RUNNING, 4);
        step(1, 0, 0, RESETTING, 0);
        step(0, 0, 0, RESETTING, 0);
        step(0, 0, 1, IDLE, 0);

        // 2초로 다시 시작한다.
        set_seconds = 16'd2;
        step(1, 0, 0, RUNNING, 2);

        // 이전 실행의 중간 카운트가 초기화됐는지 확인한다.
        repeat (3)
            step(0, 0, 0, RUNNING, 2);
        step(0, 0, 0, RUNNING, 1);

        repeat (3)
            step(0, 0, 0, RUNNING, 1);
        step(0, 0, 0, RUNNING, 0);

        // 시간이 0이 된 다음 클록에서 대기로 돌아간다.
        step(0, 0, 0, IDLE, 0);

        $display("PASS: hourglass_timer");
        $finish;
    end

endmodule
