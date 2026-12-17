`timescale 1ns / 1ps
module tb_hourglass_system;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,button=0,sample_valid=0,feed=1;
    reg signed [15:0] ax=0,ay=0,az=16384;
    reg pixel_ready=1;
    wire [2:0] state;wire [15:0] seconds,remaining,rgb;
    wire pose_valid,paused,mirror,fault,pixel_valid,first,last;
    wire [7:0] px;wire [9:0] py;
    integer samples=0,cycles=0,frames=0,saved_elapsed;
    hourglass_system #(.CLOCK_HZ(3000000),.GRAINS(8),.DEBOUNCE_CYCLES(4),
        .POSE_DWELL_SAMPLES(3),.RESET_HOLD_CYCLES(1000)) dut (
        .clk(clk),.rst(rst),.setting_button(button),.sample_valid(sample_valid),
        .ax(ax),.ay(ay),.az(az),.state(state),.set_seconds(seconds),.remaining_seconds(remaining),
        .pose_valid(pose_valid),.paused(paused),.mirror(mirror),.fault(fault),
        .pixel_valid(pixel_valid),.pixel_ready(pixel_ready),.pixel_rgb565(rgb),
        .pixel_first(first),.pixel_last(last),.pixel_x(px),.pixel_y(py),
        .raster_active(1'b0),.raster_frame_start(1'b0),.raster_x(8'd0),.raster_y(10'd0));
    always @(negedge clk)begin
        cycles=cycles+1;
        sample_valid=feed&&(cycles%400==0);
        pixel_ready=(cycles%17<13);
    end
    always @(posedge clk)begin
        #2;
        if(!rst)begin
            if(fault)$fatal(1,"integrated scene fault/deadline");
            if(pixel_valid&&pixel_ready)begin
                if((^rgb)===1'bx)$fatal(1,"undefined rendered pixel");
                if(last)frames=frames+1;
            end
        end
    end
    task wait_state;
        input [2:0] wanted;
        integer guard;
        begin
            guard=0;
            while(state!=wanted)begin @(posedge clk);#1;guard=guard+1;if(guard>800000)$fatal(1,"state timeout %0d/%0d",state,wanted);end
        end
    endtask
    initial begin
        repeat(3)@(posedge clk);@(negedge clk);rst=0;
        wait_state(1);
        if(!pose_valid||mirror||seconds!=300)$fatal(1,"initial product idle");
        @(negedge clk);button=1;repeat(12)@(posedge clk);@(negedge clk);button=0;repeat(12)@(posedge clk);#1;
        if(seconds!=60)$fatal(1,"button preset integration");
        @(negedge clk);az=-16384;
        wait_state(3);
        if(!mirror||remaining!=60)$fatal(1,"inverted start orientation/time");
        while(dut.scene.elapsed_updates<3)begin @(posedge clk);#1;end
        @(negedge clk);ax=16384;az=0;
        wait_state(4);
        repeat(100000)@(posedge clk);
        saved_elapsed=dut.scene.elapsed_updates;
        repeat(110000)@(posedge clk);#1;
        if(dut.scene.elapsed_updates!=saved_elapsed||!paused)$fatal(1,"sideways timer freeze");
        @(negedge clk);ax=0;az=-16384;
        wait_state(3);
        while(dut.scene.elapsed_updates<=saved_elapsed)begin @(posedge clk);#1;end
        @(negedge clk);az=16384;
        wait_state(5);wait_state(1);
        if(dut.scene.in_flight!=0||dut.scene.delivered_grains!=0)$fatal(1,"cancel rebuilt accounting");
        @(negedge clk);az=-16384;
        wait_state(3);
        repeat(500000)@(posedge clk);#1;
        if(frames==0)$fatal(1,"no complete display frame");
        $display("PASS tb_hourglass_system: boot, button preset, inverted start, sideways pause/resume, flip cancel/reseed, restart, frame output, %0d complete frames",frames);$finish;
    end
    initial begin #50000000;$fatal(1,"system watchdog");end
endmodule
