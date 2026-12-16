`timescale 1ns / 1ps
module tb_sand_budget;
    parameter integer TOTAL_GRAINS=1400;
    parameter integer UPDATES_PER_SECOND=30;
    localparam integer C=(TOTAL_GRAINS>0)?$clog2(TOTAL_GRAINS+1):1;
    reg clk=0;always #5 clk=!clk;
    reg rst=1,clear=0,start_event=0,enable=1,update_tick=0;
    reg [15:0] set_seconds=0;
    wire [C-1:0] target_grains;
    wire busy,done;
    integer n,expected,held;
    sand_budget #(.TOTAL_GRAINS(TOTAL_GRAINS),.UPDATES_PER_SECOND(UPDATES_PER_SECOND)) dut (
        .clk(clk),.rst(rst),.clear(clear),.start_event(start_event),
        .enable(enable),.update_tick(update_tick),.set_seconds(set_seconds),
        .target_grains(target_grains),.busy(busy),.done(done)
    );
    task start;
        input [15:0] duration;
        begin
            @(negedge clk);set_seconds=duration;start_event=1;update_tick=1;enable=1;
            @(posedge clk);#1;
            if(busy)$fatal(1,"Start incorrectly accepted a simultaneous update");
            if(duration>0 && (target_grains!==0||done!==0))$fatal(1,"Bad start");
            @(negedge clk);start_event=0;update_tick=0;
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
            @(negedge clk);update_tick=1;
            @(posedge clk);#1;
            if(!busy)$fatal(1,"Update not accepted");
            @(negedge clk);update_tick=0;
            wait_budget;
        end
    endtask
    task check_duration;
        input integer duration;
        integer total_updates,previous,last_grant,gap;
        begin
            start(duration);
            set_seconds=7; // Start must capture the original setting.
            total_updates=duration*UPDATES_PER_SECOND;
            previous=0;last_grant=0;
            for(n=1;n<=total_updates;n=n+1)begin
                tick;
                expected=(TOTAL_GRAINS*n)/total_updates;
                if(target_grains!==expected)$fatal(1,"Duration %0d update %0d: expected %0d got %0d",duration,n,expected,target_grains);
                if(done!==(n==total_updates))$fatal(1,"Wrong completion update");
                // Explicit smoothness check for the actual 1400-grain/5-minute mode.
                if(TOTAL_GRAINS==1400&&UPDATES_PER_SECOND==30&&duration==300)begin
                    if(target_grains-previous>1)$fatal(1,"One-second batching remains");
                    if(target_grains>previous)begin
                        gap=n-last_grant;
                        if(gap!=6&&gap!=7)$fatal(1,"Expected 6/7-update grain spacing, got %0d",gap);
                        last_grant=n;
                    end
                end
                previous=target_grains;
            end
            @(negedge clk);update_tick=1;
            repeat(3)begin @(posedge clk);#1;if(target_grains!=TOTAL_GRAINS||busy||!done)$fatal(1,"Completed budget changed");end
            @(negedge clk);update_tick=0;
        end
    endtask
    initial begin
        repeat(2)@(posedge clk);
        @(negedge clk);rst=0;
        check_duration(300); // Actual five-minute preset first.
        check_duration(180);
        check_duration(60);
        check_duration(1);   // Arithmetic boundary case, not a new product preset.
        check_duration(5);   // Short math example only.
        start(65535);
        for(n=1;n<=65*UPDATES_PER_SECOND;n=n+1)begin
            tick;expected=(TOTAL_GRAINS*n)/(65535*UPDATES_PER_SECOND);
            if(target_grains!=expected||done)$fatal(1,"Large-duration arithmetic");
        end
        start(300);
        @(negedge clk);update_tick=1;
        @(posedge clk);#1;
        @(negedge clk);enable=0;update_tick=0;
        wait_budget;
        if(target_grains!=TOTAL_GRAINS/(300*UPDATES_PER_SECOND))$fatal(1,"Accepted work did not finish after pause");
        held=target_grains;
        repeat(8)begin
            @(negedge clk);update_tick=1;
            @(posedge clk);#1;
            if(target_grains!=held||busy)$fatal(1,"Paused updates were accepted");
        end
        @(negedge clk);update_tick=0;enable=1;
        tick;if(target_grains!=(TOTAL_GRAINS*2)/(300*UPDATES_PER_SECOND))$fatal(1,"Resume failed");
        // Finish the final update even if the timer disables new updates immediately.
        start(1);
        for(n=1;n<UPDATES_PER_SECOND;n=n+1)tick;
        @(negedge clk);update_tick=1;
        @(posedge clk);#1;
        @(negedge clk);update_tick=0;enable=0;
        wait_budget;
        if(target_grains!=TOTAL_GRAINS||!done)$fatal(1,"Final update was lost");
        start(1);
        @(negedge clk);update_tick=1;
        @(posedge clk);#1;
        start(3);
        tick;if(target_grains!=TOTAL_GRAINS/(3*UPDATES_PER_SECOND))$fatal(1,"Restart failed");
        @(negedge clk);enable=0;clear=1;start_event=1;update_tick=1;
        @(posedge clk);#1;
        if(target_grains!==0||busy!==0||done!==0)$fatal(1,"Clear priority failed");
        @(negedge clk);clear=0;start_event=0;update_tick=0;
        start(0);
        if(target_grains!=TOTAL_GRAINS||!done||busy)$fatal(1,"Zero duration");
        @(negedge clk);rst=1;
        @(posedge clk);#1;
        if(target_grains!==0||busy!==0||done!==0)$fatal(1,"Reset failed");
        $display("PASS: sand budget %0d grains at %0d Hz, proportional targets, spacing, pause/resume, final update and restart",TOTAL_GRAINS,UPDATES_PER_SECOND);
        $finish;
    end
    initial begin #20000000;$fatal(1,"Watchdog timeout");end
endmodule
