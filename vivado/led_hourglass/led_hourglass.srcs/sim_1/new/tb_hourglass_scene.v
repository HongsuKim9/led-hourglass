`timescale 1ns / 1ps
module tb_hourglass_scene;
    parameter integer GRAINS=1400;
    localparam integer W=36,H=128,N=W*H,A=$clog2(N);
    reg clk=0;always #5 clk=!clk;
    reg rst=1,read_en=0;
    reg [A-1:0] read_addr=0;
    wire read_data,read_wall,busy,loading,seed_done,frame_start,frame_done;
    wire [A:0] grains_loaded;
    reg [N-1:0] initial_pattern;
    integer expected_count,row,slot,column,address,i,total,bottom,completion_count=0;
    hourglass_scene #(.GRAINS(GRAINS),.CYCLES_PER_FRAME(100000)) dut (
        .clk(clk),.rst(rst),.gx(10'sd0),.gy(10'sd256),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),.read_wall(read_wall),
        .busy(busy),.loading(loading),.seed_done(seed_done),.frame_start(frame_start),
        .frame_done(frame_done),.grains_loaded(grains_loaded)
    );
    function wall;
        input integer addr;
        integer x,y,e,m;
        real t;
        begin
            x=addr%W;y=addr/W;if(y<64)e=y;else e=127-y;
            if(e<=36)m=0;
            else begin t=(e-36)/26.0;if(t>1.0)t=1.0;m=$rtoi(17*t*t*(3-2*t)+0.5);end
            wall=(x<m)||(x>=36-m);
        end
    endfunction
    always @(posedge clk) begin
        if(!rst&&loading&&frame_start)$fatal(1,"Animation started during seed");
        #1;
        if(frame_done)completion_count=completion_count+1;
    end
    task check_snapshot;
        input exact_initial;
        begin
            total=0;bottom=0;
            for(i=0;i<N;i=i+1)begin
                @(negedge clk);read_en=1;read_addr=i;
                @(posedge clk);#2;
                if(busy)$fatal(1,"Snapshot overlapped a frame");
                if(read_wall!==wall(i))$fatal(1,"Wall mismatch at %0d",i);
                if(read_data&&read_wall)$fatal(1,"Seed wrote into a wall");
                if(exact_initial&&read_data!==initial_pattern[i])$fatal(1,"Initial pattern mismatch at %0d",i);
                if((^read_data)===1'bx)$fatal(1,"Uninitialized cell %0d",i);
                if(read_data)begin total=total+1;if(i>=N/2)bottom=bottom+1;end
            end
            @(negedge clk);read_en=0;
            if(total!=expected_count)$fatal(1,"Expected %0d grains, got %0d",expected_count,total);
        end
    endtask
    task wait_seed;
        integer cycles;
        begin
            cycles=0;
            while(loading)begin
                @(posedge clk);#2;cycles=cycles+1;
                if(cycles>2*N+10)$fatal(1,"Seed timeout");
            end
            if(!seed_done||busy)$fatal(1,"Bad seed completion");
            if(grains_loaded!=expected_count)$fatal(1,"Loaded-count mismatch");
            @(posedge clk);#2;if(seed_done)$fatal(1,"Seed done is not a pulse");
        end
    endtask
    initial begin
        // Reference order from the preview: lowest upper row first, center out.
        initial_pattern=0;expected_count=0;
        for(row=H/2-1;row>=0;row=row-1)for(slot=0;slot<W;slot=slot+1)begin
            if(slot%2==0)column=(W-1)/2-slot/2;else column=(W+1)/2+slot/2;
            address=row*W+column;
            if(!wall(address)&&expected_count<GRAINS)begin initial_pattern[address]=1;expected_count=expected_count+1;end
        end
        repeat(2)@(posedge clk);
        @(negedge clk);rst=0;
        wait_seed;check_snapshot(1);
        while(completion_count<1)begin @(posedge clk);#2;end
        check_snapshot(0);
        if(expected_count>0&&bottom==0)$fatal(1,"Automatic falling did not start");
        // Reset during a later frame must rebuild the exact initial scene.
        while(!frame_start)begin @(posedge clk);#2;end
        @(posedge clk);#2;
        @(negedge clk);rst=1;
        repeat(2)@(posedge clk);
        @(negedge clk);rst=0;
        wait_seed;check_snapshot(1);
        $display("PASS: scene seed %0d grains, full memory initialization, walls, auto start and reset during frame",expected_count);
        $finish;
    end
    initial begin #10000000;$fatal(1,"Watchdog timeout");end
endmodule
