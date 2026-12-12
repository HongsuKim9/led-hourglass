`timescale 1ns / 1ps

module tb_hourglass_buttons;

    localparam IDLE = 2'b00;
    localparam RUNNING = 2'b01;
    localparam PAUSED = 2'b10;
    localparam RESETTING = 2'b11;

    reg clk = 0;
    reg rst = 1;
    reg setting_button = 0;
    reg flip_event = 0;
    reg pause_req = 0;
    reg animation_done = 0;
    wire [15:0] set_seconds;
    wire [15:0] remaining_seconds;
    wire [1:0] state;
    reg [15:0] paused_remaining;

    hourglass_buttons #(
        .CYCLES_PER_TICK(100),
        .DEBOUNCE_CYCLES(3)
    ) dut (
        .clk(clk),
        .rst(rst),
        .setting_button(setting_button),
        .flip_event(flip_event),
        .pause_req(pause_req),
        .animation_done(animation_done),
        .set_seconds(set_seconds),
        .remaining_seconds(remaining_seconds),
        .state(state)
    );

    always #5 clk = ~clk;

    task hold_button;
        input level;
        input integer cycles;
        begin
            @(negedge clk);
            setting_button = level;
            repeat (cycles) begin
                @(posedge clk);
                #2;
            end
        end
    endtask

    task check;
        input [1:0] expected_state;
        input [15:0] expected_setting;
        begin
            if (state !== expected_state || set_seconds !== expected_setting) begin
                $display("FAIL at %0t: state=%b setting=%0d; expected %b %0d",
                         $time, state, set_seconds, expected_state, expected_setting);
                $fatal(1, "hourglass_buttons mismatch");
            end
        end
    endtask

    initial begin
        hold_button(0, 3);
        check(IDLE, 300);
        rst = 0;

        // Contact bounce does not change the setting.
        repeat (3) begin
            hold_button(1, 1);
            hold_button(0, 1);
        end
        hold_button(0, 10);
        check(IDLE, 300);

        hold_button(1, 12);
        check(IDLE, 60);
        hold_button(1, 20);
        check(IDLE, 60);
        hold_button(0, 12);
        check(IDLE, 60);
        hold_button(1, 12);
        check(IDLE, 180);
        hold_button(0, 12);

        // Put a flip on the exact edge that consumes the button event.
        @(negedge clk);
        setting_button = 1;
        @(posedge dut.next_event);
        @(negedge clk);
        flip_event = 1;
        @(posedge clk);
        #2;
        check(RUNNING, 180);
        if (remaining_seconds !== 16'd180)
            $fatal(1, "Start did not load the previous setting");
        @(negedge clk);
        flip_event = 0;
        hold_button(0, 12);

        // Press while running, then hold across cancel and return to IDLE.
        hold_button(1, 12);
        check(RUNNING, 180);
        @(negedge clk);
        flip_event = 1;
        @(posedge clk);
        #2;
        check(RESETTING, 180);
        if (remaining_seconds !== 16'd0)
            $fatal(1, "Cancel did not clear remaining time");
        @(negedge clk);
        flip_event = 0;
        animation_done = 1;
        @(posedge clk);
        #2;
        check(IDLE, 180);
        @(negedge clk);
        animation_done = 0;
        hold_button(1, 12);
        check(IDLE, 180);

        // Only release and a fresh press may change the setting again.
        hold_button(0, 12);
        hold_button(1, 12);
        check(IDLE, 300);

        @(negedge clk);
        flip_event = 1;
        @(posedge clk);
        #2;
        check(RUNNING, 300);
        @(negedge clk);
        flip_event = 0;
        pause_req = 1;
        @(posedge clk);
        #2;
        check(PAUSED, 300);
        paused_remaining = remaining_seconds;
        hold_button(0, 12);
        hold_button(1, 12);
        check(PAUSED, 300);
        if (remaining_seconds !== paused_remaining)
            $fatal(1, "Time changed while paused");

        // Global reset restores the setting and the timer together.
        @(negedge clk);
        rst = 1;
        setting_button = 0;
        @(posedge clk);
        #2;
        check(IDLE, 300);
        if (remaining_seconds !== 16'd0)
            $fatal(1, "Reset did not clear remaining time");

        $display("PASS: hourglass_buttons");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "hourglass_buttons timeout");
    end

endmodule
