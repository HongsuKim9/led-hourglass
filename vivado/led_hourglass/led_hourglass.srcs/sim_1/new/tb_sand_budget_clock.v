`timescale 1ns / 1ps

module tb_sand_budget_clock;
    // Accelerated clock periods; product update rate stays 30 per logical second.
    localparam PERIOD=8, RATE=30, TOTAL=12;
    localparam IDLE=2'b00, RUNNING=2'b01, PAUSED=2'b10, RESETTING=2'b11;
    reg clk=0, rst=1;
    always #5 clk=~clk;
    reg flip_event=0, pause_req=0, animation_done=0;
    reg [15:0] set_seconds=2;
    wire [15:0] remaining_seconds;
    wire [1:0] state;
    wire [3:0] target_grains;
    wire busy,done,update_tick;
    wire start_event=(state==IDLE) && flip_event;
    wire clear=((state==RUNNING)||(state==PAUSED)) && flip_event;
    wire enable=(state==RUNNING) && !pause_req && !flip_event && (remaining_seconds!=0);
    integer tick_count=0, saved_ticks, i;

    hourglass_timer #(.CYCLES_PER_TICK(PERIOD*RATE)) timer (
        .clk(clk),.rst(rst),.set_seconds(set_seconds),.flip_event(flip_event),
        .pause_req(pause_req),.animation_done(animation_done),
        .remaining_seconds(remaining_seconds),.state(state)
    );
    sand_budget_clock #(.CYCLES_PER_UPDATE(PERIOD),
        .UPDATES_PER_SECOND(RATE),.TOTAL_GRAINS(TOTAL)) dut (
        .clk(clk),.rst(rst),.clear(clear),.start_event(start_event),.enable(enable),
        .set_seconds(set_seconds),.target_grains(target_grains),
        .busy(busy),.done(done),.update_tick(update_tick)
    );
    // Sample at the accepting edge, before NBA updates change counter outputs.
    always @(posedge clk)
        if (rst || clear || start_event) tick_count=0;
        else if (update_tick) begin
            if (busy) $fatal(1,"time tick overlapped pending arithmetic");
            tick_count=tick_count+1;
        end

    task step;
        input f,p,a;
        begin
            @(negedge clk);
            flip_event=f; pause_req=p; animation_done=a;
            @(posedge clk); #1;
        end
    endtask
    task wait_ticks;
        input integer n;
        begin
            for(i=0;i<n;i=i+1) step(0,0,0);
        end
    endtask

    initial begin
        repeat(2) @(posedge clk);
        @(negedge clk); rst=0;
        wait_ticks(PERIOD*2);
        if(tick_count!=0 || target_grains!=0) $fatal(1,"ticks before start");

        step(1,0,0);
        if(state!=RUNNING) $fatal(1,"start failed");
        wait_ticks(3);
        // A partial period survives a pause; pausing must not reset either clock.
        step(0,1,0);
        repeat(PERIOD*2) step(0,1,0);
        if(state!=PAUSED || tick_count!=0 || remaining_seconds!=2)
            $fatal(1,"pause advanced time");
        step(0,0,0); // PAUSED -> RUNNING; neither clock advances on this edge.
        wait_ticks(4);
        if(tick_count!=0) $fatal(1,"early tick after resume");
        wait_ticks(1);
        if(tick_count!=1) $fatal(1,"partial period was lost");
        // Change external setting after start: captured duration must remain 2 s.
        @(negedge clk); set_seconds=60;
        wait_ticks(PERIOD*(RATE*2-1));
        if(remaining_seconds!=0 || tick_count!=RATE*2 || !busy || done)
            $fatal(1,"last update and timer expiry not aligned");
        // Timer enable is now low. Accepted final arithmetic must still finish.
        wait_ticks(4);
        if(state!=IDLE || !done || busy || target_grains!=TOTAL)
            $fatal(1,"final quota lost on IDLE");
        saved_ticks=tick_count;
        wait_ticks(PERIOD*2);
        if(tick_count!=saved_ticks || !done || target_grains!=TOTAL)
            $fatal(1,"completion not retained");

        // Restart must use a full first period, clearing the old quota.
        step(1,0,0);
        if(target_grains!=0 || done || tick_count!=0) $fatal(1,"restart failed");
        wait_ticks(PERIOD-1);
        if(tick_count!=0) $fatal(1,"restart period shortened");
        wait_ticks(1);
        if(tick_count!=1) $fatal(1,"restart period too long");
        // Cancel exactly where the next time tick would otherwise be accepted.
        wait_ticks(PERIOD-1);
        step(1,0,0);
        if(state!=RESETTING || busy || done || target_grains!=0 || tick_count!=0)
            $fatal(1,"cancel priority failed");
        wait_ticks(PERIOD*2);
        if(tick_count!=0) $fatal(1,"ticks after cancel");
        step(0,0,1);

        // A new session also clears the partial period left by cancellation.
        @(negedge clk); set_seconds=1;
        step(1,0,0);
        wait_ticks(PERIOD*RATE+4);
        if(!done || target_grains!=TOTAL || remaining_seconds!=0)
            $fatal(1,"new duration after cancellation failed");
        @(negedge clk); rst=1;
        @(posedge clk); #1;
        if(target_grains!=0 || done || busy || update_tick)
            $fatal(1,"reset failed");
        $display("PASS tb_sand_budget_clock: start, pause phase, timer alignment, expiry, restart, cancel, reset");
        $finish;
    end
    initial begin #100000; $fatal(1,"watchdog timeout"); end
endmodule
