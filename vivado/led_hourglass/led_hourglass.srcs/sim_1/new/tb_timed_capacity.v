`timescale 1ns / 1ps
module tb_timed_capacity;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,start_event=0,pause_req=0,read_en=0;
    reg [12:0] read_addr=0;
    reg signed [9:0] gx=0,gy=256;
    wire ready,busy,loading,active,done,fault,late,read_ready,read_data,read_wall,read_valid,frame_done;
    wire [20:0] elapsed;
    wire [10:0] flight,delivered,launched;
    integer i,total,bottom,frames=0;
    hourglass_timed_scene dut(.clk(clk),.rst(rst),.clear(1'b0),.start_event(start_event),.pause_req(pause_req),
        .set_seconds(16'd60),.gx(gx),.gy(gy),.read_en(read_en),.read_addr(read_addr),
        .read_ready(read_ready),.read_data(read_data),.read_wall(read_wall),.read_valid(read_valid),
        .busy(busy),.loading(loading),.start_ready(ready),.active(active),.done(done),.fault(fault),
        .deadline_miss(late),.elapsed_updates(elapsed),.in_flight(flight),.delivered_grains(delivered),
        .launched_grains(launched),.frame_done(frame_done));
    always @(posedge clk)begin
        #2;
        if(!rst&&(fault||late))$fatal(1,"default-capacity fault/deadline miss");
        if(frame_done)begin
            frames=frames+1;
            if(active&&delivered!==1400*elapsed/1800)$fatal(1,"60-second arrival oracle");
        end
    end
    initial begin
        repeat(2)@(posedge clk);
        @(negedge clk);rst=0;
        while(!ready)begin @(posedge clk);#1;end
        @(negedge clk);start_event=1;
        @(negedge clk);start_event=0;
        while(elapsed<8)begin @(posedge clk);#1;end
        @(negedge clk);pause_req=1;
        while(busy)begin @(posedge clk);#1;end
        total=0;bottom=0;
        for(i=0;i<4608;i=i+1)begin
            @(negedge clk);read_en=1;read_addr=i;
            while(!read_ready)@(negedge clk);
            @(posedge clk);#1;
            if(!read_valid||read_data&&read_wall)$fatal(1,"default-capacity read");
            if(read_data)begin total=total+1;if(i>=2304)bottom=bottom+1;end
        end
        @(negedge clk);read_en=0;
        if(total+flight!=1400||bottom!=delivered||delivered!=6||launched!=10)$fatal(1,"default-capacity conservation");
        $display("PASS tb_timed_capacity: native 1400 grains, fastest 60-second preset, 8 slots within 400000 cycles, %0d frames, conservation",frames);
        $finish;
    end
    initial begin #60000000;$fatal(1,"capacity watchdog");end
endmodule
