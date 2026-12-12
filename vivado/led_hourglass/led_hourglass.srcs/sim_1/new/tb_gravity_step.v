`timescale 1ns / 1ps
module tb_gravity_step;
    reg clk=0;always #5 clk=!clk;
    reg rst=1,update_event=0;
    reg signed [9:0] gx=0,gy=0;
    wire signed [1:0] move_x,move_y;
    wire move_valid;
    integer last_x,last_y,k,total_x,total_y;
    gravity_step dut (
        .clk(clk),.rst(rst),.update_event(update_event),.gx(gx),.gy(gy),
        .move_x(move_x),.move_y(move_y),.move_valid(move_valid)
    );
    task reset;
        begin
            @(negedge clk);rst=1;update_event=0;
            @(posedge clk);#1;
            if(move_valid!==0||move_x!==0||move_y!==0)$fatal(1,"Reset output");
            @(negedge clk);rst=0;
        end
    endtask
    task sample;
        input signed [9:0] test_x,test_y;
        begin
            @(negedge clk);gx=test_x;gy=test_y;update_event=1;
            @(posedge clk);#1;
            if(move_valid!==1)$fatal(1,"Missing valid");
            if((^{move_x,move_y})===1'bx || move_x>1||move_x< -1||move_y>1||move_y< -1)
                $fatal(1,"Invalid cell offset x=%b y=%b input=(%0d,%0d)",move_x,move_y,gx,gy);
            last_x=move_x;last_y=move_y;
            @(negedge clk);update_event=0;
            @(posedge clk);#1;
            if(move_valid!==0||move_x!==0||move_y!==0)$fatal(1,"Pulse wider than one clock");
        end
    endtask
    // Over 256 requests, each signed movement total must equal the input
    // component (clamped to +/-256), independent of the circuit implementation.
    task check_total;
        input signed [9:0] test_x,test_y;
        input integer expected_x,expected_y;
        begin
            reset;
            total_x=0;total_y=0;
            for(k=0;k<256;k=k+1)begin
                sample(test_x,test_y);
                total_x=total_x+last_x;total_y=total_y+last_y;
            end
            if(total_x!=expected_x||total_y!=expected_y)
                $fatal(1,"Vector (%0d,%0d): total (%0d,%0d), expected (%0d,%0d)",test_x,test_y,total_x,total_y,expected_x,expected_y);
        end
    endtask
    initial begin
        check_total(64,256,64,256);
        check_total(181,181,181,181);
        check_total(-181,181,-181,181);
        check_total(-181,-181,-181,-181);
        check_total(181,-181,181,-181);
        check_total(0,-256,0,-256);
        check_total(256,0,256,0);
        check_total(1,-1,1,-1);
        check_total(-512,511,-256,256);
        check_total(0,0,0,0);

        reset;
        repeat(3)begin sample(64,256);if(last_x!=0||last_y!=1)$fatal(1,"Quarter-rate spacing");end
        repeat(10)begin @(posedge clk);#1;if(move_valid||move_x||move_y)$fatal(1,"Unrequested movement");end
        sample(64,256);if(last_x!=1||last_y!=1)$fatal(1,"Fraction lost while idle");

        reset;
        repeat(3)sample(64,0); // Build a positive fractional remainder.
        repeat(3)begin sample(-64,0);if(last_x!=0)$fatal(1,"Old remainder survived reversal");end
        sample(-64,0);if(last_x!=-1)$fatal(1,"Reversal direction");

        reset;
        repeat(3)sample(64,0);
        sample(0,0); // Zero clears the remaining fraction on that axis.
        sample(64,0);if(last_x!=0)$fatal(1,"Zero did not clear remainder");
        $display("PASS: gravity movement rates, quadrants, fine tilt, idle hold, reversal, zero, saturation and one-clock pulses");
        $finish;
    end
    initial begin #200000; $fatal(1,"Watchdog timeout");end
endmodule
