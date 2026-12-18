`timescale 1ns / 1ps
// Generic WRITE-ONLY 8080 bus. No panel commands, power or reset assumptions.
// At 12 MHz the default setup/low/hold intervals are each 83.33 ns.
// CONFIG_CONFIRMED is a board/electrical guard, not a substitute for validation.
module lcd_mcu8080_write #(
    parameter integer CONFIG_CONFIRMED=0,
    parameter integer SETUP_CYCLES=1, LOW_CYCLES=1, HOLD_CYCLES=1
)(
    input wire clk,rst,enable,
    input wire valid,
    output wire ready,
    input wire dc,
    input wire [15:0] data,
    output wire idle,
    output reg cs_n,wr_n,
    output wire rd_n,
    output reg rs,
    output reg [15:0] db
);
    localparam IDLE=0,SETUP=1,LOW=2,HOLD=3;
    localparam MAX_A=(SETUP_CYCLES>LOW_CYCLES)?SETUP_CYCLES:LOW_CYCLES;
    localparam MAX_N=(MAX_A>HOLD_CYCLES)?MAX_A:HOLD_CYCLES;
    localparam WIDTH=(MAX_N<2)?1:$clog2(MAX_N);
    localparam VALID_CONFIG=CONFIG_CONFIRMED && SETUP_CYCLES>=1 && LOW_CYCLES>=1 && HOLD_CYCLES>=1;
    reg [1:0] state;
    reg [WIDTH-1:0] count;
    assign idle=(state==IDLE);
    assign ready=VALID_CONFIG&&!rst&&enable&&idle;
    assign rd_n=1'b1;
    always @(posedge clk) begin
        if(rst||!VALID_CONFIG)begin
            state<=IDLE;count<=0;cs_n<=1;wr_n<=1;rs<=0;db<=0;
        end else case(state)
            IDLE:if(valid&&ready)begin
                db<=data;rs<=dc;cs_n<=0;wr_n<=1;
                count<=SETUP_CYCLES-1;state<=SETUP;
            end
            SETUP:if(count==0)begin wr_n<=0;count<=LOW_CYCLES-1;state<=LOW;end
                else count<=count-1'b1;
            LOW:if(count==0)begin wr_n<=1;count<=HOLD_CYCLES-1;state<=HOLD;end
                else count<=count-1'b1;
            HOLD:if(count==0)begin cs_n<=1;state<=IDLE;end
                else count<=count-1'b1;
            default:begin state<=IDLE;cs_n<=1;wr_n<=1;end
        endcase
    end
endmodule
