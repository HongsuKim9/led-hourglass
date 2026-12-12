`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/04 19:54:24
// Design Name: 
// Module Name: timer_core
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module timer_core (
    input wire clk,
    input wire rst,
    input wire tick_1s,

    input wire [15:0] set_seconds,
    input wire flip_event,
    input wire pause_req,
    input wire animation_done,

    output reg  [15:0] remaining_seconds,
    output reg  [1:0]  state
);

    localparam IDLE = 2'b00;
    localparam RUNNING = 2'b01;
    localparam PAUSED = 2'b10;
    localparam RESETTING = 2'b11;

    reg [1:0] next_state;

    // 다음 상태를 계산하는 조합논리
    always@(*) begin
        next_state = state;
    
        case(state)
            IDLE: begin
            if (flip_event)
                next_state = RUNNING;
            end
            
            RUNNING: begin
                if (flip_event)
                    next_state = RESETTING;
                else if (remaining_seconds == 0)
                    next_state = IDLE;
                else if (pause_req)
                    next_state = PAUSED;
            end
            
            PAUSED: begin
                if(flip_event)
                    next_state = RESETTING;
                else if (!pause_req)
                    next_state = RUNNING;
            end 
            
            RESETTING: begin
                if(animation_done)
                    next_state = IDLE;
            end
            
            default : next_state = IDLE;
        endcase
    end
    // 클록에 맞춰 현재 상태와 남은 시간을 갱신하는 순차논리
    always@(posedge clk) begin
        if(rst) begin
            state <= IDLE;
            remaining_seconds <= 16'd0;
        end
        else begin
            state <= next_state;
            
            case (state)
                IDLE: begin
                    if (flip_event)
                        remaining_seconds <= set_seconds;
                end
    
                RUNNING: begin
                    if (flip_event)
                        remaining_seconds <= 16'd0;
                    else if (!pause_req && tick_1s &&
                             remaining_seconds != 0)
                        remaining_seconds <= remaining_seconds - 16'd1;
                end
    
                PAUSED: begin
                    if (flip_event)
                        remaining_seconds <= 16'd0;
                end
    
                RESETTING: begin
                    remaining_seconds <= 16'd0;
                end
    
                default: begin
                    remaining_seconds <= 16'd0;
                end
            endcase
        end
    end
endmodule
