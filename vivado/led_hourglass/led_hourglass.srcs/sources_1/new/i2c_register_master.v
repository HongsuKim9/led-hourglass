`timescale 1ns / 1ps
// Single-master, open-drain I2C register write or repeated-START burst read.
// read_length=0 writes write_data; 1..12 reads that many bytes.
module i2c_register_master #(
    parameter integer CLOCK_HZ=12000000,I2C_HZ=100000,
    parameter integer TIMEOUT_CYCLES=CLOCK_HZ/20
)(
    input wire clk,rst,start,
    input wire [6:0] address,
    input wire [7:0] register_addr,write_data,
    input wire [3:0] read_length,
    inout wire scl,sda,
    output wire busy,
    output reg done,error,rx_valid,
    output reg [3:0] rx_index,
    output reg [7:0] rx_data
);
    localparam integer HALF=(CLOCK_HZ/(2*I2C_HZ)>1)?CLOCK_HZ/(2*I2C_HZ):2;
    localparam IDLE=0,START_FREE=1,START_DROP=2,TX_LOW=3,TX_HIGH=4,
        ACK_LOW=5,ACK_HIGH=6,RE_LOW=7,RE_HIGH=8,RE_DROP=9,
        RX_LOW=10,RX_HIGH=11,MA_LOW=12,MA_HIGH=13,STOP_LOW=14,STOP_HIGH=15,STOP_FREE=16;
    reg [4:0] state;
    reg [$clog2(HALF+1)-1:0] phase;
    reg [$clog2(TIMEOUT_CYCLES+1)-1:0] timeout_count;
    (* ASYNC_REG="TRUE" *) reg scl_meta,scl_sync,sda_meta,sda_sync;
    reg scl_low,sda_low;
    reg [7:0] tx,received,reg_latched,data_latched;
    reg [6:0] address_latched;
    reg [3:0] length_latched;
    reg [2:0] bit_index;
    reg [1:0] byte_phase;
    wire high_wait=(state==START_FREE)||(state==START_DROP)||(state==TX_HIGH)||
        (state==ACK_HIGH)||(state==RE_HIGH)||(state==RE_DROP)||(state==RX_HIGH)||
        (state==MA_HIGH)||(state==STOP_HIGH)||(state==STOP_FREE);
    wire blocked=high_wait&&!scl_sync;
    wire half_done=(phase==HALF-1)&&!blocked;
    assign scl=scl_low?1'b0:1'bz;
    assign sda=sda_low?1'b0:1'bz;
    assign busy=(state!=IDLE);
    always @(*)begin
        scl_low=0;sda_low=0;
        case(state)
            START_DROP,RE_DROP,STOP_HIGH: sda_low=1;
            TX_LOW,TX_HIGH:begin scl_low=(state==TX_LOW);sda_low=!tx[bit_index];end
            ACK_LOW,RE_LOW,RX_LOW: scl_low=1;
            MA_LOW,MA_HIGH:begin scl_low=(state==MA_LOW);sda_low=(rx_index+1<length_latched);end
            STOP_LOW:begin scl_low=1;sda_low=1;end
            default:begin end
        endcase
    end
    always @(posedge clk)begin
        if(rst)begin scl_meta<=1;scl_sync<=1;sda_meta<=1;sda_sync<=1;end
        else begin scl_meta<=scl;scl_sync<=scl_meta;sda_meta<=sda;sda_sync<=sda_meta;end
    end
    task transition;
        input [4:0] next;
        begin state<=next;phase<=0;timeout_count<=0;end
    endtask
    always @(posedge clk)begin
        if(rst)begin
            state<=IDLE;phase<=0;timeout_count<=0;done<=0;error<=0;rx_valid<=0;rx_index<=0;rx_data<=0;
            tx<=0;received<=0;reg_latched<=0;data_latched<=0;address_latched<=0;length_latched<=0;
            bit_index<=7;byte_phase<=0;
        end else begin
            done<=0;rx_valid<=0;
            if(busy)begin
                timeout_count<=timeout_count+1'b1;
                if(blocked)phase<=0;else if(phase<HALF-1)phase<=phase+1'b1;
            end
            case(state)
                IDLE:if(start)begin
                    error<=0;rx_index<=0;address_latched<=address;reg_latched<=register_addr;
                    data_latched<=write_data;length_latched<=read_length;
                    tx<={address,1'b0};byte_phase<=0;bit_index<=7;transition(START_FREE);
                    if(read_length>12)begin error<=1;done<=1;state<=IDLE;end
                end
                START_FREE:if(half_done&&sda_sync)transition(START_DROP);
                START_DROP:if(half_done)transition(TX_LOW);
                TX_LOW:if(half_done)transition(TX_HIGH);
                TX_HIGH:if(half_done)begin
                    if(bit_index==0)transition(ACK_LOW);
                    else begin bit_index<=bit_index-1'b1;transition(TX_LOW);end
                end
                ACK_LOW:if(half_done)transition(ACK_HIGH);
                ACK_HIGH:if(half_done)begin
                    if(sda_sync)begin error<=1;transition(STOP_LOW);end
                    else case(byte_phase)
                        0:begin tx<=reg_latched;bit_index<=7;byte_phase<=1;transition(TX_LOW);end
                        1:if(length_latched!=0)transition(RE_LOW);
                          else begin tx<=data_latched;bit_index<=7;byte_phase<=2;transition(TX_LOW);end
                        2:transition(STOP_LOW);
                        3:begin bit_index<=7;transition(RX_LOW);end
                    endcase
                end
                RE_LOW:if(half_done)transition(RE_HIGH);
                RE_HIGH:if(half_done)transition(RE_DROP);
                RE_DROP:if(half_done)begin tx<={address_latched,1'b1};bit_index<=7;byte_phase<=3;transition(TX_LOW);end
                RX_LOW:if(half_done)transition(RX_HIGH);
                RX_HIGH:if(half_done)begin
                    received[bit_index]<=sda_sync;
                    if(bit_index==0)begin
                        rx_data<={received[7:1],sda_sync};rx_valid<=1;transition(MA_LOW);
                    end else begin bit_index<=bit_index-1'b1;transition(RX_LOW);end
                end
                MA_LOW:if(half_done)transition(MA_HIGH);
                MA_HIGH:if(half_done)begin
                    if(rx_index+1<length_latched)begin rx_index<=rx_index+1'b1;bit_index<=7;transition(RX_LOW);end
                    else transition(STOP_LOW);
                end
                STOP_LOW:if(half_done)transition(STOP_HIGH);
                STOP_HIGH:if(half_done)transition(STOP_FREE);
                STOP_FREE:if(half_done)begin transition(IDLE);done<=1;end
                default:transition(IDLE);
            endcase
            if(busy&&timeout_count==TIMEOUT_CYCLES-1)begin
                state<=IDLE;phase<=0;timeout_count<=0;done<=1;error<=1;
            end
        end
    end
endmodule
