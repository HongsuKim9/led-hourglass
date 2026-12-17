`timescale 1ns / 1ps
// Vendor-supplied profile loader. No built-in LCD register values.
// 32-bit tokens: 00=SPI word (bit29 keep-CS, low WORD_BITS raw bits),
// 01=wait milliseconds (low 22 bits), 10=end, 11=invalid.
// CONFIG_CONFIRMED=0 parks power/backlight off and reset asserted.
module lcd_spi_init #(
    parameter integer CLOCK_HZ=12000000,SPI_HZ=1000000,WORD_BITS=9,SPI_MODE=0,
    parameter integer CONFIG_CONFIRMED=0,PROFILE_WORDS=0,
    parameter PROFILE_FILE="",
    parameter [32*((PROFILE_WORDS>0)?PROFILE_WORDS:1)-1:0] PROFILE_DATA=0,
    parameter integer POWER_WAIT_CYCLES=CLOCK_HZ/100,
    parameter integer RESET_LOW_CYCLES=CLOCK_HZ/1000,
    parameter integer RESET_WAIT_CYCLES=CLOCK_HZ/10,
    parameter integer BACKLIGHT_WAIT_CYCLES=CLOCK_HZ/5
)(
    input wire clk,rst,
    output reg power_en,reset_n,backlight_en,cs_n,sck,sda,initialized,error,
    output wire configuration_missing
);
    localparam integer HALF=(CLOCK_HZ/(2*SPI_HZ)>1)?CLOCK_HZ/(2*SPI_HZ):2;
    localparam integer ROM_DEPTH=(PROFILE_WORDS>0)?PROFILE_WORDS:1;
    localparam OFF=0,POWER=1,RESET_LOW=2,RESET_WAIT=3,FETCH=4,
        SPI_SETUP=5,SPI_LEAD=6,SPI_TRAIL=7,DELAY=8,LIGHT_WAIT=9,READY=10,ERROR=11;
    reg [3:0] state;
    reg [31:0] timer,delay_cycles;
    reg [$clog2(ROM_DEPTH+1)-1:0] index;
    reg [31:0] profile[0:ROM_DEPTH-1];
    reg [WORD_BITS-1:0] word;
    reg [$clog2(WORD_BITS)-1:0] bit_index;
    reg keep_cs;
    wire cpol=(SPI_MODE>=2),cpha=(SPI_MODE%2)!=0;
    integer profile_index;
    assign configuration_missing=!CONFIG_CONFIRMED||(PROFILE_WORDS==0)||((PROFILE_FILE=="")&&(PROFILE_DATA==0));
    initial begin
        for(profile_index=0;profile_index<ROM_DEPTH;profile_index=profile_index+1)
            profile[profile_index]=PROFILE_DATA[profile_index*32+:32];
        if(PROFILE_WORDS>0&&PROFILE_FILE!="")$readmemh(PROFILE_FILE,profile);
    end
    always @(posedge clk)begin
        if(rst)begin
            state<=OFF;timer<=0;index<=0;word<=0;bit_index<=0;keep_cs<=0;delay_cycles<=0;
            power_en<=0;reset_n<=0;backlight_en<=0;cs_n<=1;sck<=cpol;sda<=0;initialized<=0;error<=0;
        end else begin
            case(state)
                OFF:if(!configuration_missing)begin power_en<=1;timer<=0;state<=POWER;end
                POWER:if(timer>=POWER_WAIT_CYCLES-1)begin timer<=0;state<=RESET_LOW;end else timer<=timer+1'b1;
                RESET_LOW:if(timer>=RESET_LOW_CYCLES-1)begin timer<=0;reset_n<=1;state<=RESET_WAIT;end else timer<=timer+1'b1;
                RESET_WAIT:if(timer>=RESET_WAIT_CYCLES-1)begin timer<=0;state<=FETCH;end else timer<=timer+1'b1;
                FETCH:begin
                    timer<=0;
                    if(index>=PROFILE_WORDS)state<=ERROR;
                    else case(profile[index][31:30])
                        0:begin
                            word<=profile[index][WORD_BITS-1:0];keep_cs<=profile[index][29];
                            bit_index<=WORD_BITS-1;cs_n<=0;sck<=cpol;
                            if(!cpha)sda<=profile[index][WORD_BITS-1];
                            state<=SPI_SETUP;
                        end
                        1:begin
                            delay_cycles<=profile[index][21:0]*(CLOCK_HZ/1000);cs_n<=1;state<=DELAY;
                        end
                        2:begin cs_n<=1;initialized<=1;timer<=0;state<=LIGHT_WAIT;end
                        default:state<=ERROR;
                    endcase
                end
                SPI_SETUP:if(timer>=HALF-1)begin
                    timer<=0;sck<=!cpol;if(cpha)sda<=word[bit_index];state<=SPI_LEAD;
                end else timer<=timer+1'b1;
                SPI_LEAD:if(timer>=HALF-1)begin
                    timer<=0;sck<=cpol;
                    if(bit_index==0)begin
                        index<=index+1'b1;state<=SPI_TRAIL;
                    end else begin
                        bit_index<=bit_index-1'b1;
                        if(!cpha)sda<=word[bit_index-1'b1];
                        state<=SPI_SETUP;
                    end
                end else timer<=timer+1'b1;
                SPI_TRAIL:if(timer>=HALF-1)begin
                    timer<=0;if(!keep_cs)cs_n<=1;state<=FETCH;
                end else timer<=timer+1'b1;
                DELAY:if(timer>=delay_cycles)begin timer<=0;index<=index+1'b1;state<=FETCH;end else timer<=timer+1'b1;
                LIGHT_WAIT:if(timer>=BACKLIGHT_WAIT_CYCLES-1)begin backlight_en<=1;state<=READY;end else timer<=timer+1'b1;
                READY:state<=READY;
                ERROR:begin error<=1;initialized<=0;backlight_en<=0;cs_n<=1;sck<=cpol;state<=ERROR;end
                default:state<=ERROR;
            endcase
        end
    end
endmodule
