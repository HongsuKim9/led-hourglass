`timescale 1ns / 1ps
module tb_sand_animation;
    parameter integer CYCLES_PER_FRAME=256;
    localparam integer WIDTH=4, HEIGHT=6, N=WIDTH*HEIGHT, A=$clog2(N);
    reg clk=0; always #5 clk=!clk;
    reg rst=1,edit_en=0,edit_data=0,read_en=0;
    reg [A-1:0] edit_addr=0,read_addr=0;
    wire read_data,busy,frame_start,frame_done;
    integer phase=0,starts=0,completions=0,skipped_busy=0,skipped_edit=0;
    integer base_starts,base_done,i,row;
    reg expected_start,pending_request=0;

    sand_animation #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.VESSEL_WALLS(0),.CYCLES_PER_FRAME(CYCLES_PER_FRAME)) dut (
        .clk(clk),.rst(rst),.edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .gx(10'sd0),.gy(10'sd256),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),
        .busy(busy),.frame_start(frame_start),.frame_done(frame_done)
    );

    // Check the public start signal against an independent periodic schedule.
    always @(posedge clk) begin
        if(rst) begin
            phase=0;
            pending_request=0;
            if(frame_start !== 0) $fatal(1,"Start during reset");
        end else begin
            expected_start=pending_request&&!edit_en;
            if(frame_start !== expected_start) $fatal(1,"Wrong start cadence at phase %0d",phase);
            pending_request=(phase==CYCLES_PER_FRAME-1)&&!busy&&!edit_en;
            if(phase==CYCLES_PER_FRAME-1) begin
                if(busy) skipped_busy=skipped_busy+1;
                if(!busy&&edit_en) skipped_edit=skipped_edit+1;
                phase=0;
            end else phase=phase+1;
            if(frame_start) starts=starts+1;
        end
        #1;
        if(frame_done) completions=completions+1;
    end

    task wait_idle;
        begin while(busy) begin @(posedge clk); #2; end end
    endtask
    // Hold a harmless write to the empty bottom-right cell to block new starts
    // while reading a stable snapshot through the public read port.
    task check_one_grain;
        input integer expected_row;
        begin
            @(negedge clk); edit_en=1; edit_addr=N-1; edit_data=0;
            for(i=0;i<N;i=i+1) begin
                read_en=1; read_addr=i;
                @(posedge clk); #2;
                if(read_data !== (i==expected_row*WIDTH))
                    $fatal(1,"Cell %0d differs from one grain at row %0d",i,expected_row);
                @(negedge clk);
            end
            read_en=0;
        end
    endtask

    initial begin
        repeat(2) @(posedge clk);
        @(negedge clk); rst=0;
        wait_idle;
        @(negedge clk); edit_en=1; edit_addr=0; edit_data=1;
        @(posedge clk); #2;
        base_starts=starts; base_done=completions;
        repeat(CYCLES_PER_FRAME*2+2) begin @(posedge clk); #2; end
        if(starts!=base_starts) $fatal(1,"Started while editing");
        if(skipped_edit==0) $fatal(1,"Edit/tick overlap not exercised");
        @(negedge clk); edit_en=0;
        while(completions<base_done+3) begin @(posedge clk); #2; end
        check_one_grain(3);

        @(negedge clk); edit_en=0;
        while(completions<base_done+HEIGHT+2) begin @(posedge clk); #2; end
        check_one_grain(HEIGHT-1);

        // Interrupt a later frame, then verify the sequential clear completes.
        @(negedge clk); edit_en=0;
        while(!busy) begin @(posedge clk); #2; end
        @(negedge clk); rst=1;
        repeat(2) @(posedge clk);
        @(negedge clk); rst=0;
        wait_idle;
        @(negedge clk); edit_en=1; edit_addr=N-1; edit_data=0; read_en=1;
        for(i=0;i<N;i=i+1) begin
            read_addr=i; @(posedge clk); #2;
            if(read_data !== 0) $fatal(1,"Reset clear failed at %0d",i);
            @(negedge clk);
        end
        if(CYCLES_PER_FRAME==8 && skipped_busy==0) $fatal(1,"Busy skip not exercised");
        $display("PASS: periodic animation, interval %0d clocks, auto falling, edit priority, busy skip, reset",CYCLES_PER_FRAME);
        $finish;
    end
    initial begin #2000000; $fatal(1,"Watchdog timeout"); end
endmodule
