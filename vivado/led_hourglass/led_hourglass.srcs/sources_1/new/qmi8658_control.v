`timescale 1ns / 1ps
// QMI8658C Rev 0.9 profile. Locked, coherent 12-byte accel+gyro samples.
// CTRL9 acknowledgement is STATUSINT read-clear for THIS documented profile.
module qmi8658_control #(
    parameter integer CLOCK_HZ=12000000,
    parameter integer BOOT_CYCLES=CLOCK_HZ/10,RETRY_CYCLES=CLOCK_HZ/2,
    parameter integer POLL_CYCLES=CLOCK_HZ/200,
    parameter integer LOCK_DELAY_CYCLES=(CLOCK_HZ*20+999999)/1000000
)(
    input wire clk,rst,bus_ready,bus_done,bus_error,rx_valid,
    input wire [3:0] rx_index,
    input wire [7:0] rx_data,
    output wire command_valid,
    output reg [6:0] address,
    output reg [7:0] register_addr,write_data,
    output reg [3:0] read_length,
    output reg initialized,error,sample_valid,
    output reg signed [15:0] ax,ay,az,gyro_x,gyro_y,gyro_z
);
    localparam POWER=0,WHO=1,WHO_WAIT=2,RESET=3,RESET_WAIT=4,SETTLE_RESET=5,
        CFG=6,CFG_WAIT=7,CMD=8,CMD_WAIT=9,ENABLE=10,ENABLE_WAIT=11,
        SETTLE_SENSOR=12,POLL_DELAY=13,POLL=14,POLL_WAIT=15,LOCK_DELAY=16,
        DATA=17,DATA_WAIT=18,RETRY=19;
    reg [4:0] state;
    reg [31:0] timer;
    reg [2:0] config_index,warmup;
    reg [6:0] command_polls;
    reg [7:0] first_byte,bytes[0:11];
    wire issuing=(state==WHO)||(state==RESET)||(state==CFG)||(state==CMD)||
        (state==ENABLE)||(state==POLL)||(state==DATA);
    assign command_valid=issuing&&bus_ready;
    always @(*)begin
        register_addr=0;write_data=0;read_length=0;
        case(state)
            WHO:begin register_addr=0;read_length=1;end
            RESET:begin register_addr=8'h60;write_data=8'hb0;end
            CFG:case(config_index)
                0:begin register_addr=8'h08;write_data=0;end
                1:begin register_addr=8'h02;write_data=8'h40;end
                2:begin register_addr=8'h03;write_data=8'h06;end
                3:begin register_addr=8'h04;write_data=8'h56;end
                4:begin register_addr=8'h0b;write_data=8'h01;end
                default:begin register_addr=8'h0a;write_data=8'h12;end
            endcase
            CMD,POLL:begin register_addr=8'h2d;read_length=1;end
            ENABLE:begin register_addr=8'h08;write_data=8'h83;end
            DATA:begin register_addr=8'hb5;read_length=12;end
            default:begin end
        endcase
    end
    task retry;
        begin state<=RETRY;timer<=0;initialized<=0;error<=1;end
    endtask
    always @(posedge clk)begin
        if(rst)begin
            state<=POWER;timer<=0;address<=7'h6b;config_index<=0;warmup<=0;command_polls<=0;
            initialized<=0;error<=0;sample_valid<=0;first_byte<=0;
            ax<=0;ay<=0;az<=0;gyro_x<=0;gyro_y<=0;gyro_z<=0;
        end else begin
            sample_valid<=0;
            if(rx_valid)begin
                if(rx_index==0)first_byte<=rx_data;
                if(rx_index<12)bytes[rx_index]<=rx_data;
            end
            case(state)
                POWER:if(timer>=BOOT_CYCLES-1)begin state<=WHO;timer<=0;end else timer<=timer+1'b1;
                WHO:if(command_valid)state<=WHO_WAIT;
                WHO_WAIT:if(bus_done)begin
                    if(bus_error||first_byte!=8'h05)begin
                        if(address==7'h6b)begin address<=7'h6a;state<=WHO;end else retry;
                    end else state<=RESET;
                end
                RESET:if(command_valid)state<=RESET_WAIT;
                RESET_WAIT:if(bus_done)begin if(bus_error)retry;else begin timer<=0;state<=SETTLE_RESET;end end
                SETTLE_RESET:if(timer>=BOOT_CYCLES-1)begin config_index<=0;state<=CFG;end else timer<=timer+1'b1;
                CFG:if(command_valid)state<=CFG_WAIT;
                CFG_WAIT:if(bus_done)begin
                    if(bus_error)retry;
                    else if(config_index==5)begin command_polls<=0;state<=CMD;end
                    else begin config_index<=config_index+1'b1;state<=CFG;end
                end
                CMD:if(command_valid)state<=CMD_WAIT;
                CMD_WAIT:if(bus_done)begin
                    if(bus_error||command_polls==100)retry;
                    else if(first_byte[7])state<=ENABLE;
                    else begin command_polls<=command_polls+1'b1;state<=CMD;end
                end
                ENABLE:if(command_valid)state<=ENABLE_WAIT;
                ENABLE_WAIT:if(bus_done)begin if(bus_error)retry;else begin timer<=0;state<=SETTLE_SENSOR;end end
                SETTLE_SENSOR:if(timer>=BOOT_CYCLES-1)begin
                    timer<=0;warmup<=0;initialized<=1;error<=0;state<=POLL_DELAY;
                end else timer<=timer+1'b1;
                POLL_DELAY:if(timer>=POLL_CYCLES-1)begin timer<=0;state<=POLL;end else timer<=timer+1'b1;
                POLL:if(command_valid)state<=POLL_WAIT;
                POLL_WAIT:if(bus_done)begin
                    if(bus_error)retry;
                    else if(first_byte==1||first_byte==3)begin timer<=0;state<=LOCK_DELAY;end
                    else begin timer<=0;state<=POLL_DELAY;end
                end
                LOCK_DELAY:if(timer>=LOCK_DELAY_CYCLES-1)state<=DATA;else timer<=timer+1'b1;
                DATA:if(command_valid)state<=DATA_WAIT;
                DATA_WAIT:if(bus_done)begin
                    if(bus_error)retry;
                    else begin
                        if(warmup<5)warmup<=warmup+1'b1;
                        else begin
                            ax<={bytes[1],bytes[0]};ay<={bytes[3],bytes[2]};az<={bytes[5],bytes[4]};
                            gyro_x<={bytes[7],bytes[6]};gyro_y<={bytes[9],bytes[8]};gyro_z<={bytes[11],bytes[10]};
                            sample_valid<=1;
                        end
                        timer<=0;state<=POLL_DELAY;
                    end
                end
                RETRY:if(timer>=RETRY_CYCLES-1)begin address<=7'h6b;timer<=0;state<=POWER;end else timer<=timer+1'b1;
                default:retry;
            endcase
        end
    end
endmodule
