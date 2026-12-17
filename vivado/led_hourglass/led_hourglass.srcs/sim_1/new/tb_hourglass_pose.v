`timescale 1ns / 1ps
module tb_hourglass_pose;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,valid=0;
    reg signed [15:0] ax=0,ay=0,az=16384;
    wire signed [9:0] gx,gy;
    wire pose_valid,pause_req,flip_event,negative;
    integer flips=0;
    hourglass_pose #(.CLOCK_HZ(10000),.FILTER_SHIFT(0),.DWELL_SAMPLES(3),.STALE_CYCLES(100)) dut (
        .clk(clk),.rst(rst),.sample_valid(valid),.ax(ax),.ay(ay),.az(az),.gx(gx),.gy(gy),
        .pose_valid(pose_valid),.pause_req(pause_req),.flip_event(flip_event),.negative_end_up(negative));
    always @(posedge clk)begin #1;if(flip_event)flips=flips+1;end
    task sample;
        input signed [15:0] x,z;
        begin
            @(negedge clk);ax=x;az=z;valid=1;
            @(negedge clk);valid=0;
            repeat(3)@(posedge clk);
        end
    endtask
    initial begin
        repeat(2)@(posedge clk);@(negedge clk);rst=0;
        repeat(7)sample(0,16384);
        if(!pose_valid||pause_req||negative||flips!=0||gy!=256)$fatal(1,"initial reference");
        repeat(3)sample(14189,8192); // 60 degrees: retain RUNNING.
        if(pause_req)$fatal(1,"pause threshold too early");
        repeat(3)sample(15396,5604); // 70 degrees: pause.
        if(!pause_req)$fatal(1,"sideways pause");
        repeat(3)sample(14189,8192);
        if(!pause_req)$fatal(1,"resume hysteresis");
        repeat(3)sample(11585,11585);
        if(pause_req)$fatal(1,"upright resume");
        repeat(8)sample(0,-16384);
        if(!negative||flips!=1||pause_req)$fatal(1,"stable inversion");
        repeat(8)sample(0,-16384);
        if(flips!=1)$fatal(1,"repeated flip while held");
        repeat(3)sample(0,0);
        if(pose_valid||!pause_req)$fatal(1,"freefall rejection");
        repeat(7)sample(0,-16384);
        repeat(110)@(posedge clk);#1;
        if(pose_valid||!pause_req)$fatal(1,"stale sensor");
        $display("PASS tb_hourglass_pose: 65/50 degree hysteresis, inversion dwell, no retrigger, norm rejection, stale timeout");$finish;
    end
endmodule
