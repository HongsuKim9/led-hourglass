`timescale 1ns / 1ps
module tb_sand_grid_bram;
    parameter integer WIDTH=4, HEIGHT=6;
    localparam integer N=WIDTH*HEIGHT;
    localparam integer A=(N>1)?$clog2(N):1;
    reg clk=0; always #5 clk=!clk;
    reg rst=1, step_event=0, edit_en=0, edit_data=0, read_en=0;
    reg [A-1:0] edit_addr=0, read_addr=0;
    wire read_data,busy,frame_done;
    reg [N-1:0] expected;
    reg prefer=0;
    integer i,f;
    sand_grid_bram #(.WIDTH(WIDTH),.HEIGHT(HEIGHT)) dut (
        .clk(clk),.rst(rst),.step_event(step_event),
        .move_x(2'sd0),.move_y(2'sd1),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),
        .busy(busy),.frame_done(frame_done)
    );
    task wait_idle;
        integer cycles;
        begin
            cycles=0;
            while (busy) begin
                @(posedge clk); #1; cycles=cycles+1;
                if (cycles>N*20+20) $fatal(1,"busy timeout");
            end
        end
    endtask
    task check_grid;
        integer k;
        begin
            for(k=0;k<N;k=k+1) begin
                @(negedge clk); read_en=1; read_addr=k;
                @(posedge clk); #1;
                if(read_data !== expected[k]) $fatal(1,"cell %0d: got %b expected %b",k,read_data,expected[k]);
            end
            @(negedge clk); read_en=0;
        end
    endtask
    // Independent in-place software model of the original falling rules.
    task model_frame;
        integer k,target,x;
        begin
            prefer=!prefer;
            for(k=N-1;k>=0;k=k-1) if(expected[k] && k<N-WIDTH) begin
                target=k; x=k%WIDTH;
                if(!expected[k+WIDTH]) target=k+WIDTH;
                else if(prefer) begin
                    if(x<WIDTH-1 && !expected[k+WIDTH+1]) target=k+WIDTH+1;
                    else if(x>0 && !expected[k+WIDTH-1]) target=k+WIDTH-1;
                end else begin
                    if(x>0 && !expected[k+WIDTH-1]) target=k+WIDTH-1;
                    else if(x<WIDTH-1 && !expected[k+WIDTH+1]) target=k+WIDTH+1;
                end
                if(target!=k) begin expected[k]=0; expected[target]=1; end
            end
        end
    endtask
    task advance;
        begin
            model_frame;
            @(negedge clk); step_event=1;
            @(posedge clk); #1;
            if(!busy) $fatal(1,"Frame did not start");
            @(negedge clk); step_event=0;
            // Requests and edits while busy must be ignored.
            edit_en=1; edit_addr=N-1; edit_data=0; step_event=1;
            @(negedge clk); edit_en=0; step_event=0;
            wait_idle;
            if(!frame_done) $fatal(1,"Missing completion pulse");
            @(posedge clk); #1;
            if(frame_done) $fatal(1,"Completion not a one-clock pulse");
            check_grid;
        end
    endtask
    initial begin
        expected=0;
        repeat(2) @(posedge clk);
        @(negedge clk); rst=0;
        wait_idle; check_grid;
        advance; // Empty frame.
        for(i=0;i<N;i=i+1) begin
            expected[i]=(i%5==0)||(i%7==0);
            @(negedge clk); edit_en=1; edit_addr=i; edit_data=expected[i];
            @(posedge clk); #1;
        end
        // Edit must win over simultaneous step_event.
        @(negedge clk); step_event=1; edit_addr=0; edit_data=1; expected[0]=1;
        @(posedge clk); #1; if(busy) $fatal(1,"Edit priority");
        @(negedge clk); edit_en=0; step_event=0;
        check_grid;
        for(f=0;f<HEIGHT+2;f=f+1) advance;
        // Full grid: every grain stays, including all boundaries.
        for(i=0;i<N;i=i+1) begin
            @(negedge clk); edit_en=1; edit_addr=i; edit_data=1;
            @(posedge clk); #1;
        end
        @(negedge clk); edit_en=0; expected={N{1'b1}};
        advance;
        // Reset in the middle of a scan must clear all memory again.
        @(negedge clk); step_event=1;
        @(negedge clk); step_event=0;
        repeat(8) @(posedge clk);
        @(negedge clk); rst=1;
        @(posedge clk); #1;
        @(negedge clk); rst=0; expected=0; prefer=0;
        wait_idle; check_grid; advance;
        $display("PASS: %0dx%0d BRAM sand, reference frames, bounds, busy requests, reset and initialization",WIDTH,HEIGHT);
        $finish;
    end
    initial begin #200000000; $fatal(1,"Watchdog timeout"); end
endmodule
