`timescale 1ns / 1ps
module tb_hourglass_app;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,setting_event=0,flip_event=0,pose_valid=1,pause_req=0,pose_negative=0;
    reg loading=1,ready=0,accepted=0,done=0,fault=0;
    wire [2:0] state;wire [15:0] seconds;
    wire clear,start,pause,mirror;
    hourglass_app #(.CLOCK_HZ(1000),.RESET_HOLD_CYCLES(4)) dut (
        .clk(clk),.rst(rst),.setting_event(setting_event),.flip_event(flip_event),
        .pose_valid(pose_valid),.pause_req(pause_req),.pose_negative(pose_negative),
        .scene_loading(loading),.scene_start_ready(ready),.scene_start_accepted(accepted),
        .scene_done(done),.scene_fault(fault),.state(state),.set_seconds(seconds),
        .scene_clear(clear),.mirror(mirror),.scene_start(start),.scene_pause(pause));
    task step;
        begin @(posedge clk);#1;@(negedge clk);end
    endtask
    initial begin
        repeat(2)step;rst=0;step;loading=0;step;
        if(state!=1||seconds!=300)$fatal(1,"boot idle");
        setting_event=1;step;setting_event=0;
        if(seconds!=60)$fatal(1,"setting preset");
        flip_event=1;setting_event=1;pose_negative=1;step;flip_event=0;setting_event=0;
        if(state!=2||!clear||seconds!=60||!mirror)$fatal(1,"flip precedence/start preparation");
        step;ready=1;#1;if(!start)$fatal(1,"start handshake");
        accepted=1;step;accepted=0;ready=0;
        if(state!=3||pause)$fatal(1,"running");
        pause_req=1;step;if(state!=4||!pause)$fatal(1,"pause");
        pause_req=0;step;if(state!=3||pause)$fatal(1,"resume");
        pose_valid=0;step;if(state!=4||!pause)$fatal(1,"missing sensor pause");
        pose_valid=1;step;
        flip_event=1;pose_negative=0;step;flip_event=0;
        if(state!=5||!clear||!mirror)$fatal(1,"cancel/reseed");
        loading=1;repeat(8)step;if(state!=5)$fatal(1,"reset did not wait for seed");
        loading=0;repeat(6)step;if(state!=1)$fatal(1,"reset settle idle");
        flip_event=1;step;flip_event=0;step;ready=1;accepted=1;step;accepted=0;ready=0;
        done=1;step;if(state!=6)$fatal(1,"completion");done=0;
        fault=1;step;if(state!=7)$fatal(1,"fault state");
        $display("PASS tb_hourglass_app: presets, flip priority, start handshake, pause/resume, reset settle, done/fault");$finish;
    end
endmodule
