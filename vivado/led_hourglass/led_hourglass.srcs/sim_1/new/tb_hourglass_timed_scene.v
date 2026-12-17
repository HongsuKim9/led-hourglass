`timescale 1ns / 1ps
module tb_hourglass_timed_scene;
    localparam N=36*128,A=$clog2(N),TOTAL=8,PERIOD=80000;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,clear=0,start_event=0,pause_req=0,read_en=0;
    reg signed [9:0] gx=0,gy=256;
    reg [A-1:0] read_addr=0;
    wire read_ready,read_data,read_wall,read_valid,busy,loading,start_ready,start_accepted;
    wire active,time_done,done,fault,deadline_miss,frame_start,frame_done;
    wire [15:0] remaining;
    wire [20:0] elapsed;
    wire [3:0] target,departure,inflight,launched,delivered,corrected;
    wire launch_event,arrival_event,outlet,event_corrected;
    integer total,bottom,i,left_count=0,right_count=0,frame_count=0,saved_time,saved_delivered;
    reg [N-1:0] snapshot,previous;
    hourglass_timed_scene #(.GRAINS(TOTAL),.CYCLES_PER_UPDATE(PERIOD)) dut (
        .clk(clk),.rst(rst),.clear(clear),.start_event(start_event),.pause_req(pause_req),
        .set_seconds(16'd1),.gx(gx),.gy(gy),.read_en(read_en),.read_addr(read_addr),
        .read_ready(read_ready),.read_data(read_data),.read_wall(read_wall),.read_valid(read_valid),
        .busy(busy),.loading(loading),.start_ready(start_ready),.start_accepted(start_accepted),
        .active(active),.time_done(time_done),.done(done),.fault(fault),.deadline_miss(deadline_miss),
        .remaining_seconds(remaining),.elapsed_updates(elapsed),.target_grains(target),.departure_target(departure),
        .in_flight(inflight),.launched_grains(launched),.delivered_grains(delivered),.corrected_grains(corrected),
        .launch_event(launch_event),.arrival_event(arrival_event),.event_outlet(outlet),.event_corrected(event_corrected),
        .frame_start(frame_start),.frame_done(frame_done));
    always @(posedge clk)begin
        #2;
        if(!rst&&!clear)begin
            if(fault||deadline_miss)$fatal(1,"scene fault or missed slot");
            if(dut.flight_left+dut.flight_right!==inflight)$fatal(1,"flight lane accounting");
            if(launch_event)begin if(outlet)right_count=right_count+1;else left_count=left_count+1;end
            if(frame_done)begin
                frame_count=frame_count+1;
                if(active||time_done)begin
                    if(delivered!==TOTAL*elapsed/30)$fatal(1,"arrival time oracle");
                    if(launched!==((TOTAL*(elapsed+5)/30>TOTAL)?TOTAL:TOTAL*(elapsed+5)/30))$fatal(1,"departure time oracle");
                end
            end
        end
    end
    task idle;
        begin while(busy)begin @(posedge clk);#1;end end
    endtask
    task check_memory;
        begin
            total=0;bottom=0;
            for(i=0;i<N;i=i+1)begin
                @(negedge clk);read_en=1;read_addr=i;
                while(!read_ready)@(negedge clk);
                @(posedge clk);#1;
                if(!read_valid)$fatal(1,"read handshake");
                if(read_wall&&read_data)$fatal(1,"sand in wall");
                if((^read_data)===1'bx)$fatal(1,"uninitialized memory");
                snapshot[i]=read_data;
                if(read_data)begin total=total+1;if(i>=N/2)bottom=bottom+1;end
            end
            @(negedge clk);read_en=0;
            if(total+inflight!=TOTAL||bottom!=delivered||TOTAL-total!=inflight)
                $fatal(1,"memory conservation %0d flight %0d bottom %0d delivered %0d",total,inflight,bottom,delivered);
        end
    endtask
    task start;
        begin
            while(!start_ready)begin @(posedge clk);#1;end
            @(negedge clk);start_event=1;
            #1;
            if(!start_accepted)$fatal(1,"start not ready");
            @(negedge clk);start_event=0;
        end
    endtask
    initial begin
        repeat(2)@(posedge clk);
        @(negedge clk);rst=0;
        while(loading)begin @(posedge clk);#1;end
        check_memory;start;
        while(elapsed<8)begin @(posedge clk);#1;end
        @(negedge clk);pause_req=1;
        idle;check_memory;previous=snapshot;
        saved_time=elapsed;saved_delivered=delivered;
        @(negedge clk);gx=256;gy=0;
        repeat(PERIOD*3)@(posedge clk);
        idle;check_memory;
        if(elapsed!=saved_time||delivered!=saved_delivered||snapshot===previous)
            $fatal(1,"pause must freeze transfers but keep within-chamber motion");
        @(negedge clk);gx=0;gy=256;pause_req=0;
        while(!done)begin @(posedge clk);#1;end
        idle;check_memory;
        if(elapsed!=30||remaining!=0||delivered!=TOTAL||inflight!=0)$fatal(1,"timed completion");

        // Cancel with a reservation outstanding, rebuild, then stress compensation.
        @(negedge clk);clear=1;
        repeat(2)@(posedge clk);
        @(negedge clk);clear=0;
        while(loading)begin @(posedge clk);#1;end
        start;
        while(inflight==0)begin @(posedge clk);#1;end
        @(negedge clk);clear=1;
        repeat(2)@(posedge clk);
        @(negedge clk);clear=0;gx=256;gy=0;
        while(loading)begin @(posedge clk);#1;end
        idle;check_memory;
        if(inflight!=0||launched!=0||delivered!=0)$fatal(1,"cancel reset accounting");
        start;
        while(!done)begin @(posedge clk);#1;end
        idle;check_memory;
        if(corrected==0)$fatal(1,"horizontal compensation not exercised");
        $display("PASS tb_hourglass_timed_scene: native 36x128, time targets, BRAM conservation, pause motion, in-flight cancel, horizontal compensation, %0d frames",frame_count);
        $finish;
    end
    initial begin #150000000;$fatal(1,"watchdog");end
endmodule
