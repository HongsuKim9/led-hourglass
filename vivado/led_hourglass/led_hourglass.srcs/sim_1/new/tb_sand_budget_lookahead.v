`timescale 1ns / 1ps
module tb_sand_budget_lookahead;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,start_event=0,tick=0;
    reg [15:0] seconds=300;
    wire [10:0] target;
    wire busy,done;
    integer n,k,expected;
    sand_budget #(.LOOKAHEAD_UPDATES(5)) dut (
        .clk(clk),.rst(rst),.clear(1'b0),.start_event(start_event),.enable(1'b1),
        .update_tick(tick),.set_seconds(seconds),.target_grains(target),.busy(busy),.done(done));
    task settle;
        integer watchdog;
        begin
            watchdog=0;
            while(busy)begin @(posedge clk);#1;watchdog=watchdog+1;if(watchdog>1500)$fatal(1,"busy timeout");end
        end
    endtask
    initial begin
        repeat(2)@(posedge clk);
        @(negedge clk);rst=0;
        for(k=0;k<3;k=k+1)begin
            case(k)0:seconds=300;1:seconds=180;2:seconds=60;endcase
            @(negedge clk);start_event=1;
            @(posedge clk);#1;
            @(negedge clk);start_event=0;
            settle;
            if(target!==1400*5/(seconds*30))$fatal(1,"initial lead target");
            for(n=1;n<=seconds*30;n=n+1)begin
                @(negedge clk);tick=1;
                @(posedge clk);#1;
                @(negedge clk);tick=0;
                settle;
                expected=1400*(n+5)/(seconds*30);if(expected>1400)expected=1400;
                if(target!==expected)$fatal(1,"lead oracle %0d %0d %0d",n,target,expected);
            end
            if(!done||target!=1400)$fatal(1,"lead completion");
        end
        $display("PASS tb_sand_budget_lookahead: 1400 grains, 60/180/300 s, independent lookahead oracle");$finish;
    end
endmodule
