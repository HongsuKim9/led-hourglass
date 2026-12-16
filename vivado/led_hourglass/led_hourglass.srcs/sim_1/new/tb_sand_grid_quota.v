`timescale 1ns / 1ps
module tb_sand_grid_quota;
    parameter integer W=36,H=128;
    localparam integer N=W*H,A=$clog2(N),TOTAL=8;
    reg clk=0; always #5 clk=~clk;
    reg rst=1,step_event=0,quota_clear=0,source_bottom=0,transfer_enable=1;
    reg signed [1:0] move_x=0,move_y=1;
    reg [3:0] target_grains=0;
    reg timed_mode=0;
    wire [3:0] timed_target;
    wire budget_busy,budget_done,budget_tick;
    wire [3:0] selected_target=timed_mode?timed_target:target_grains;
    reg edit_en=0,edit_data=0,read_en=0;
    reg [A-1:0] edit_addr=0,read_addr=0;
    wire read_data,read_wall,busy,frame_done,crossing_forward,crossing_reverse;
    wire [3:0] transferred_grains;
    reg [N-1:0] snapshot,previous;
    integer ledger=0,down_events=0,up_events=0,frames=0;
    integer x,y,k,n,total,bottom;
    sand_grid_quota #(.WIDTH(W),.HEIGHT(H),.TOTAL_GRAINS(TOTAL)) dut (
        .clk(clk),.rst(rst),.step_event(step_event),.move_x(move_x),.move_y(move_y),
        .quota_clear(quota_clear),.source_bottom(source_bottom),
        .transfer_enable(transfer_enable),.target_grains(selected_target),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),
        .read_wall(read_wall),.busy(busy),.frame_done(frame_done),
        .transferred_grains(transferred_grains),
        .crossing_forward(crossing_forward),.crossing_reverse(crossing_reverse)
    );
    // Final scenario connects the previously written timebase, not manual quotas.
    // One logical second is accelerated to 1,200,000 clocks (30 x 40,000).
    sand_budget_clock #(.CYCLES_PER_UPDATE(40_000),
        .UPDATES_PER_SECOND(30),.TOTAL_GRAINS(TOTAL)) budget (
        .clk(clk),.rst(rst),.clear(1'b0),
        .start_event(quota_clear&&timed_mode),
        .enable(timed_mode&&transfer_enable),.set_seconds(16'd1),
        .target_grains(timed_target),.busy(budget_busy),.done(budget_done),
        .update_tick(budget_tick)
    );
    always @(posedge clk) begin
        if(rst || (quota_clear&&!busy)) ledger=0;
        else begin
            if(crossing_forward) begin ledger=ledger+1;down_events=down_events+1;end
            if(crossing_reverse) begin ledger=ledger-1;up_events=up_events+1;end
        end
        #2;
        if(transferred_grains!==ledger || ledger<0 || ledger>TOTAL)
            $fatal(1,"crossing ledger mismatch: reg=%0d expected=%0d",transferred_grains,ledger);
        if(ledger>selected_target) $fatal(1,"net transfer exceeded current target");
    end
    task wait_idle;
        integer cycles;
        begin
            cycles=0;
            while(busy) begin
                @(posedge clk);#1;cycles=cycles+1;
                if(cycles>N*25) $fatal(1,"frame timeout");
            end
        end
    endtask
    task check_grid;
        integer address;
        begin
            wait_idle;total=0;bottom=0;
            for(address=0;address<N;address=address+1) begin
                @(negedge clk);read_en=1;read_addr=address;
                @(posedge clk);#1;
                if(read_data && read_wall) $fatal(1,"sand in wall");
                snapshot[address]=read_data;
                if(read_data)begin total=total+1;if(address>=(H/2)*W)bottom=bottom+1;end
            end
            @(negedge clk);read_en=0;
            if(total!=TOTAL) $fatal(1,"grain loss/duplication: %0d",total);
            if((!source_bottom && bottom!=transferred_grains) ||
                (source_bottom && TOTAL-bottom!=transferred_grains))
                $fatal(1,"memory occupancy differs from net crossing count");
        end
    endtask
    task frame;
        begin
            @(negedge clk);step_event=1;
            @(negedge clk);step_event=0;
            wait_idle;
            if(!frame_done)$fatal(1,"missing frame_done");
            frames=frames+1;
            check_grid;
        end
    endtask
    task seed_session;
        input bottom_source;
        begin
            @(negedge clk);rst=1;
            repeat(2) @(posedge clk);
            @(negedge clk);rst=0;
            wait_idle;
            source_bottom=bottom_source;
            for(y=H/2-5;y<H/2-1;y=y+1)for(x=W/2-1;x<=W/2;x=x+1)begin
                @(negedge clk);edit_en=1;edit_data=1;
                if(bottom_source)edit_addr=(H-1-y)*W+x;
                else edit_addr=y*W+x;
                @(posedge clk);#1;
            end
            @(negedge clk);edit_en=0;quota_clear=1;
            @(posedge clk);#1;
            @(negedge clk);quota_clear=0;
            check_grid;
        end
    endtask
    task frames_until;
        input integer expected;
        integer limit;
        begin
            limit=0;
            while(transferred_grains!=expected)begin
                frame;limit=limit+1;
                if(limit>80)$fatal(1,"quota did not reach %0d",expected);
            end
        end
    endtask
    initial begin
        seed_session(0);
        previous=snapshot;
        repeat(5) frame;
        if(transferred_grains!=0 || snapshot===previous)
            $fatal(1,"closed neck must still allow motion inside source");
        target_grains=1;
        frames_until(1);
        repeat(4) frame;
        if(transferred_grains!=1)$fatal(1,"single-grain target overshot");
        target_grains=3;
        frames_until(3);
        repeat(4) frame;
        if(transferred_grains!=3)$fatal(1,"quota overshot inside a frame");

        // Pause blocks crossing, but same-half horizontal motion continues.
        @(negedge clk);transfer_enable=0;move_x=1;move_y=0;
        previous=snapshot;
        repeat(3) frame;
        if(transferred_grains!=3 || snapshot===previous)
            $fatal(1,"pause stopped animation or allowed crossing");
        @(negedge clk);move_x=0;move_y=-1;
        repeat(5) frame;
        if(transferred_grains!=3)$fatal(1,"paused reverse crossing");
        @(negedge clk);transfer_enable=1;
        frames_until(0);
        if(up_events<3)$fatal(1,"reverse accounting not exercised");
        // Return flow frees allowance: the same target can be reached again.
        @(negedge clk);move_y=1;
        frames_until(3);
        @(negedge clk);target_grains=TOTAL;
        frames_until(TOTAL);

        seed_session(0);
        @(negedge clk);target_grains=2;move_x=1;move_y=1;
        frames_until(2);
        repeat(3) frame;
        if(transferred_grains!=2)$fatal(1,"diagonal crossing quota overshot");
        @(negedge clk);move_x=0;

        // Bottom-source session reverses the meaning of physical down/up.
        seed_session(1);
        @(negedge clk);target_grains=2;move_y=-1;
        frames_until(2);
        repeat(3) frame;
        if(transferred_grains!=2)$fatal(1,"bottom-source quota overshot");
        @(negedge clk);move_y=1;
        frames_until(0);

        // If pause arrives after erase, PLACE must complete without losing sand.
        seed_session(0);
        @(negedge clk);target_grains=1;move_y=1;
        // Start frames until the first already-authorized crossing is pending.
        fork
            begin
                wait(crossing_forward===1'b1);
                @(negedge clk);transfer_enable=0;
            end
            begin
                for(n=0;n<6;n=n+1) frame;
            end
        join
        if(transferred_grains!=1)$fatal(1,"accepted crossing lost on pause");
        repeat(3) frame;
        if(transferred_grains!=1)$fatal(1,"extra paused crossing");

        // End-to-end quota path: second_tick -> budget -> grid authorization.
        @(negedge clk);rst=1;timed_mode=1;transfer_enable=1;
        seed_session(0);
        for(n=0;n<100 && (!budget_done || transferred_grains!=TOTAL);n=n+1) frame;
        if(!budget_done || timed_target!=TOTAL || transferred_grains!=TOTAL)
            $fatal(1,"timed budget did not drive complete transfer");
        $display("PASS tb_sand_grid_quota: %0dx%0d, %0d frames, quotas, diagonal, pause, reverse, source orientation, conservation, timed budget",W,H,frames);
        $finish;
    end
    initial begin #200000000; $fatal(1,"watchdog timeout"); end
endmodule
