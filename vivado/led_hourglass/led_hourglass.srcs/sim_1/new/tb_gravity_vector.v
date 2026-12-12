`timescale 1ns / 1ps

module tb_gravity_vector;
    reg signed [9:0] gx, gy;
    wire [9:0] abs_gx, abs_gy;

    gravity_vector dut (
        .gx(gx), .gy(gy), .abs_gx(abs_gx), .abs_gy(abs_gy)
    );

    // No clock is needed: allow the combinational outputs to settle, then check.
    task check;
        input signed [9:0] test_gx, test_gy;
        input [9:0] expected_x, expected_y;
        begin
            gx=test_gx;
            gy=test_gy;
            #1;
            if (abs_gx !== expected_x || abs_gy !== expected_y)
                $fatal(1,"gx=%0d gy=%0d: got (%0d,%0d), expected (%0d,%0d)",
                    gx,gy,abs_gx,abs_gy,expected_x,expected_y);
        end
    endtask

    initial begin
        check(   0,    0,   0,   0);
        check(   0,  256,   0, 256); // Down.
        check( 256,    0, 256,   0); // Right.
        check(   0, -256,   0, 256); // Up.
        check(-256,    0, 256,   0); // Left.
        check( 181,  181, 181, 181);
        check(-181,  181, 181, 181);
        check(-181, -181, 181, 181);
        check( 181, -181, 181, 181);
        check(  -1,    1,   1,   1);
        check(   1,   -1,   1,   1);
        check(-512,  511, 512, 511); // Signed input minimum, unsigned magnitude.
        check( 511, -512, 511, 512);
        check(   0, -512,   0, 512); // Change gx while gy holds.
        check(   0,    0,   0,   0);
        $display("PASS: gravity vector magnitudes, axis directions, quadrants and signed limits");
        $finish;
    end
endmodule
