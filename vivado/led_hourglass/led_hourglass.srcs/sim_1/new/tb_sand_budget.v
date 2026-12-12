`timescale 1ns / 1ps
module tb_sand_budget;
    parameter integer TOTAL_GRAINS=12;
    localparam integer C=(TOTAL_GRAINS>0)?$clog2(TOTAL_GRAINS+1):1;
    reg clk=0;always #5 clk=!clk;
    reg rst=1,clear=0,start_event=0,enable=1,tick_1s=0;
    reg [15:0] set_seconds=0;
    wire [C-1:0] target_grains;
    wire busy,done;
    integer second,expected,held;
    sand_budget #(.TOTAL_GRAINS(TOTAL_GRAINS)) dut (
        .clk(clk),.rst(rst),.clear(clear),.start_event(start_event),
        .enable(enable),.tick_1s(tick_1s),.set_seconds(set_seconds),
        .target_grains(target_grains),.busy(busy),.done(done)
    );
    task start;
        input [15:0] duration;
        begin
            @(negedge clk);set_seconds=duration;start_event=1;tick_1s=1;enable=1;
            @(posedge clk);#1;
            if(busy)$fatal(1,"Start incorrectly accepted a simultaneous tick");
            if(duration>0 && (target_grains!==0||done!==0))$fatal(1,"Bad start");
            @(negedge clk);start_event=0;tick_1s=0;
        end
    endtask
    task wait_budget;
        integer cycles;
        begin
            cycles=0;
            while(busy)begin
                @(posedge clk);#1;cycles=cycles+1;
                if(cycles>TOTAL_GRAINS+5)$fatal(1,"Budget arithmetic timeout");
            end
        end
    endtask
    task tick;
        begin
            @(negedge clk);tick_1s=1;
            @(posedge clk);#1;
            if(!busy)$fatal(1,"Tick not accepted");
            @(negedge clk);tick_1s=0;
            wait_budget;
        end
    endtask
    task check_duration;
        input integer duration;
        begin
            start(duration);
            // Changing the external setting must not alter a running budget.
            set_seconds=7;
            for(second=1;second<=duration;second=second+1)begin
                tick;
                expected=(TOTAL_GRAINS*second)/duration;
                if(target_grains!==expected)$fatal(1,"Duration %0d second %0d: expected %0d got %0d",duration,second,expected,target_grains);
                if(done!==(second==duration))$fatal(1,"Wrong completion time");
            end
            @(negedge clk);tick_1s=1;
            repeat(3)begin @(posedge clk);#1;if(target_grains!=TOTAL_GRAINS||busy||!done)$fatal(1,"Completed budget changed");end
            @(negedge clk);tick_1s=0;
        end
    endtask
    initial begin
        repeat(2)@(posedge clk);
        @(negedge clk);rst=0;
        check_duration(5); // With 12 grains: 2,4,7,9,12.
        check_duration(1);
        check_duration(60);
        check_duration(180);
        check_duration(300);
        // Large divisor exercises the extra remainder bit with 1400 grains.
        start(65535);
        for(second=1;second<=65;second=second+1)begin
            tick;expected=(TOTAL_GRAINS*second)/65535;
            if(target_grains!=expected||done)$fatal(1,"Large-duration arithmetic");
        end
        // Pause blocks new seconds; already accepted work must finish.
        start(5);
        @(negedge clk);tick_1s=1;
        @(posedge clk);#1;
        @(negedge clk);enable=0;tick_1s=0;
        wait_budget;
        if(target_grains!=TOTAL_GRAINS/5)$fatal(1,"Accepted tick did not finish after pause");
        held=target_grains;
        repeat(8)begin
            @(negedge clk);tick_1s=1;
            @(posedge clk);#1;
            if(target_grains!=held||busy)$fatal(1,"Paused ticks were accepted");
        end
        @(negedge clk);tick_1s=0;enable=1;
        wait_budget;
        if(target_grains!=TOTAL_GRAINS/5)$fatal(1,"Paused ticks were counted");
        tick;if(target_grains!=(TOTAL_GRAINS*2)/5)$fatal(1,"Resume failed");
        // On the final second the timer may stop immediately. Finish its budget.
        start(1);
        @(negedge clk);tick_1s=1;
        @(posedge clk);#1;
        @(negedge clk);tick_1s=0;enable=0;
        wait_budget;
        if(target_grains!=TOTAL_GRAINS||!done)$fatal(1,"Final tick was lost when timer stopped");
        // A start aborts old in-flight arithmetic.
        start(1);
        @(negedge clk);tick_1s=1;
        @(posedge clk);#1;
        start(3);
        tick;if(target_grains!=TOTAL_GRAINS/3)$fatal(1,"Restart failed");
        // Clear wins over a simultaneous start/tick even while paused.
        @(negedge clk);enable=0;clear=1;start_event=1;tick_1s=1;
        @(posedge clk);#1;
        if(target_grains!==0||busy!==0||done!==0)$fatal(1,"Clear priority failed");
        @(negedge clk);clear=0;start_event=0;tick_1s=0;
        start(0);
        if(target_grains!=TOTAL_GRAINS||!done||busy)$fatal(1,"Zero duration");
        @(negedge clk);rst=1;
        @(posedge clk);#1;
        if(target_grains!==0||busy!==0||done!==0)$fatal(1,"Reset failed");
        $display("PASS: sand budget %0d grains, proportional targets, 1/3/5 minute settings, pause/resume, captured setting, restart and clear",TOTAL_GRAINS);
        $finish;
    end
    initial begin #2000000;$fatal(1,"Watchdog timeout");end
endmodule
