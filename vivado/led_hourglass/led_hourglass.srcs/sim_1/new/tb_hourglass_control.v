`timescale 1ns / 1ps

module tb_hourglass_control;

    localparam IDLE      = 2'b00;
    localparam RUNNING   = 2'b01;
    localparam PAUSED    = 2'b10;
    localparam RESETTING = 2'b11;

    reg clk = 0;
    reg rst = 1;
    reg next_event = 0;
    reg flip_event = 0;
    reg pause_req = 0;
    reg animation_done = 0;
    wire [15:0] set_seconds;
    wire [15:0] remaining_seconds;
    wire [1:0] state;
    integer seconds_left;

    hourglass_control #(.CYCLES_PER_TICK(4)) dut (
        .clk(clk),
        .rst(rst),
        .next_event(next_event),
        .flip_event(flip_event),
        .pause_req(pause_req),
        .animation_done(animation_done),
        .set_seconds(set_seconds),
        .remaining_seconds(remaining_seconds),
        .state(state)
    );

    always #5 clk = ~clk;

    task step;
        input button_event;
        input flip;
        input pause;
        input anim_done;
        input [1:0] expected_state;
        input [15:0] expected_setting;
        input [15:0] expected_remaining;
        begin
            @(negedge clk);
            next_event = button_event;
            flip_event = flip;
            pause_req = pause;
            animation_done = anim_done;

            @(posedge clk);
            #1;
            if (state !== expected_state ||
                set_seconds !== expected_setting ||
                remaining_seconds !== expected_remaining) begin
                $display("FAIL at %0t: state=%b setting=%0d remaining=%0d; expected %b %0d %0d",
                         $time, state, set_seconds, remaining_seconds,
                         expected_state, expected_setting, expected_remaining);
                $fatal(1, "hourglass_control mismatch");
            end
        end
    endtask

    initial begin
        // step(button, flip, pause, animation_done, state, setting, remaining)
        step(0, 0, 0, 0, IDLE, 300, 0);
        rst = 0;

        // Select 60 -> 180 -> 300 -> 60, with separate button pulses.
        step(1, 0, 0, 0, IDLE, 60, 0);
        step(0, 0, 0, 0, IDLE, 60, 0);
        step(1, 0, 0, 0, IDLE, 180, 0);
        step(0, 0, 0, 0, IDLE, 180, 0);
        step(1, 0, 0, 0, IDLE, 300, 0);
        step(0, 0, 0, 0, IDLE, 300, 0);
        step(1, 0, 0, 0, IDLE, 60, 0);
        step(0, 0, 0, 0, IDLE, 60, 0);

        // A simultaneous button event is ignored when starting.
        step(1, 1, 0, 0, RUNNING, 60, 60);
        step(0, 0, 0, 0, RUNNING, 60, 60);
        step(1, 0, 0, 0, RUNNING, 60, 60);
        step(0, 0, 1, 0, PAUSED, 60, 60);
        step(1, 0, 1, 0, PAUSED, 60, 60);
        step(0, 0, 0, 0, RUNNING, 60, 60);
        step(0, 0, 0, 0, RUNNING, 60, 60);
        step(0, 0, 0, 0, RUNNING, 60, 59);

        // Cancel, ignore button events during RESETTING, then select again.
        step(1, 1, 0, 0, RESETTING, 60, 0);
        step(0, 0, 0, 0, RESETTING, 60, 0);
        step(1, 0, 0, 0, RESETTING, 60, 0);
        step(0, 0, 0, 1, IDLE, 60, 0);
        step(1, 0, 0, 0, IDLE, 180, 0);
        step(0, 0, 0, 0, IDLE, 180, 0);
        step(1, 1, 0, 0, RUNNING, 180, 180);

        // Reset during a run restores both the FSM and the default setting.
        @(negedge clk);
        rst = 1;
        step(0, 0, 0, 0, IDLE, 300, 0);
        rst = 0;
        step(1, 0, 0, 0, IDLE, 60, 0);
        step(0, 0, 0, 0, IDLE, 60, 0);
        step(0, 1, 0, 0, RUNNING, 60, 60);

        for (seconds_left = 60; seconds_left > 0; seconds_left = seconds_left - 1) begin
            repeat (3)
                step(0, 0, 0, 0, RUNNING, 60, seconds_left);
            step(0, 0, 0, 0, RUNNING, 60, seconds_left - 1);
        end
        step(0, 0, 0, 0, IDLE, 60, 0);
        step(1, 0, 0, 0, IDLE, 180, 0);

        $display("PASS: hourglass_control");
        $finish;
    end

    // Prevent a broken clock or an unexpected wait from hanging the test.
    initial begin
        #100000;
        $fatal(1, "hourglass_control timeout");
    end

endmodule
