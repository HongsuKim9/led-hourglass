`timescale 1ns / 1ps
// Product control. The scene owns time; there is no second competing countdown.
module hourglass_app #(
    parameter integer CLOCK_HZ=12000000,RESET_HOLD_CYCLES=CLOCK_HZ/2
)(
    input wire clk,rst,setting_event,flip_event,pose_valid,pause_req,pose_negative,
    input wire scene_loading,scene_start_ready,scene_start_accepted,scene_done,scene_fault,
    output reg [2:0] state,
    output wire [15:0] set_seconds,
    output reg scene_clear,mirror,
    output wire scene_start,scene_pause
);
    localparam BOOT=0,IDLE=1,STARTING=2,RUNNING=3,PAUSED=4,RESETTING=5,DONE=6,FAULT=7;
    reg [$clog2(RESET_HOLD_CYCLES+1)-1:0] settling;
    wire setting_enable=((state==IDLE)||(state==DONE))&&!flip_event;
    time_setting settings(.clk(clk),.rst(rst),.enable(setting_enable),.next_event(setting_event),.set_seconds(set_seconds));
    assign scene_start=(state==STARTING)&&scene_start_ready&&pose_valid&&!pause_req;
    assign scene_pause=!pose_valid||pause_req||((state!=RUNNING)&&(state!=STARTING));
    always @(posedge clk)begin
        if(rst)begin state<=BOOT;scene_clear<=0;mirror<=0;settling<=0;end
        else begin
            scene_clear<=0;
            if(scene_fault)state<=FAULT;
            else case(state)
                BOOT:if(pose_valid)begin
                    if(mirror!=pose_negative)begin mirror<=pose_negative;scene_clear<=1;end
                    else if(!scene_loading)state<=IDLE;
                end
                IDLE:if(flip_event&&pose_valid)begin
                    mirror<=pose_negative;scene_clear<=1;state<=STARTING;
                end
                DONE:begin
                    if(flip_event&&pose_valid)begin mirror<=pose_negative;scene_clear<=1;state<=STARTING;end
                    else if(setting_event)state<=IDLE;
                end
                STARTING:if(scene_start_accepted)state<=pause_req?PAUSED:RUNNING;
                RUNNING,PAUSED:begin
                    if(flip_event&&pose_valid)begin
                        // Cancel reservations and rebuild on the now lower end;
                        // settle before IDLE. Not a full physical drain simulation.
                        scene_clear<=1;settling<=0;state<=RESETTING;
                    end else if(scene_done)state<=DONE;
                    else if(pause_req||!pose_valid)state<=PAUSED;
                    else state<=RUNNING;
                end
                RESETTING:if(!scene_loading&&!scene_clear)begin
                    if(settling==RESET_HOLD_CYCLES-1)state<=IDLE;
                    else settling<=settling+1'b1;
                end
                FAULT:state<=FAULT;
                default:state<=BOOT;
            endcase
        end
    end
endmodule
