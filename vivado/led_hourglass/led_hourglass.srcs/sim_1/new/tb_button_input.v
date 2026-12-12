`timescale 1ns / 1ps

module tb_button_input;

    reg clk = 0;
    reg rst = 1;
    reg button_in = 0;
    wire button_level;
    wire press_event;
    integer pulse_count = 0;
    reg previous_event = 0;

    button_input #(.DEBOUNCE_CYCLES(3)) dut (
        .clk(clk),
        .rst(rst),
        .button_in(button_in),
        .button_level(button_level),
        .press_event(press_event)
    );

    always #5 clk = ~clk;

    // Observe registered outputs after their nonblocking updates.
    always @(posedge clk) begin
        #1;
        if (rst) begin
            pulse_count = 0;
            previous_event = 0;
        end
        else begin
            if (press_event === 1'b1) begin
                pulse_count = pulse_count + 1;
                if (previous_event)
                    $fatal(1, "press_event lasted more than one clock");
            end
            previous_event = press_event;
        end
    end

    task hold_button;
        input level;
        input integer cycles;
        begin
            @(negedge clk);
            button_in = level;
            repeat (cycles) begin
                @(posedge clk);
                #2;
            end
        end
    endtask

    task check;
        input integer expected_pulses;
        input expected_level;
        begin
            if (pulse_count !== expected_pulses ||
                button_level !== expected_level) begin
                $display("FAIL at %0t: pulses=%0d level=%b, expected %0d %b",
                         $time, pulse_count, button_level,
                         expected_pulses, expected_level);
                $fatal(1, "button_input mismatch");
            end
        end
    endtask

    initial begin
        hold_button(0, 3);
        check(0, 0);
        rst = 0;
        hold_button(0, 8);

        // A pulse shorter than the debounce interval must be ignored.
        hold_button(1, 2);
        hold_button(0, 8);
        check(0, 0);

        // Press bounce must not produce any events.
        repeat (3) begin
            hold_button(1, 1);
            hold_button(0, 1);
        end
        hold_button(0, 8);
        check(0, 0);

        // A stable press produces one event, including while held.
        hold_button(1, 12);
        check(1, 1);
        hold_button(1, 20);
        check(1, 1);

        // Release bounce must not re-arm the button prematurely.
        repeat (3) begin
            hold_button(0, 1);
            hold_button(1, 1);
        end
        hold_button(1, 8);
        check(1, 1);
        hold_button(0, 12);
        check(1, 0);

        hold_button(1, 12);
        check(2, 1);
        hold_button(0, 12);
        check(2, 0);

        @(negedge clk);
        rst = 1;
        hold_button(0, 3);
        check(0, 0);
        rst = 0;
        hold_button(0, 8);
        check(0, 0);

        $display("PASS: button_input");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "button_input timeout");
    end

endmodule
