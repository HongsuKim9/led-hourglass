`timescale 1ns / 1ps
// Panel-independent frame packetizer: vendor prefix, then 16-bit pixels.
// Prefix entries are {D/C, data[15:0]}, first entry in the LOW 17 bits.
// No guessed CASET/PASET/RAMWR, pixel format or initialization is embedded.
// enable must mean: correct panel initialized and RGB565/MCU16 verified.
// Reset this block, bus writer AND pixel producer together to abort a frame.
module lcd_mcu_frame #(
    parameter integer CONFIG_CONFIRMED=0,
    parameter integer FRAME_PIXELS=180*640,
    parameter integer PREFIX_CAPACITY=16,PREFIX_WORDS=0,
    parameter [17*PREFIX_CAPACITY-1:0] PREFIX_DATA=0
)(
    input wire clk,rst,enable,
    input wire pixel_valid,pixel_first,pixel_last,
    input wire [15:0] pixel_rgb565,
    output wire pixel_ready,
    output wire bus_valid,bus_dc,
    output wire [15:0] bus_data,
    input wire bus_ready,bus_idle,
    output reg frame_done,fault,
    output wire configuration_missing
);
    localparam WAIT_FRAME=0,PREFIX=1,PIXELS=2,DRAIN=3;
    localparam COUNT_WIDTH=(FRAME_PIXELS<2)?1:$clog2(FRAME_PIXELS);
    localparam INDEX_WIDTH=(PREFIX_CAPACITY<2)?1:$clog2(PREFIX_CAPACITY);
    localparam CONFIG_OK=CONFIG_CONFIRMED && FRAME_PIXELS>=1 &&
        PREFIX_WORDS>=1 && PREFIX_WORDS<=PREFIX_CAPACITY;
    reg [1:0] state;
    reg [COUNT_WIDTH-1:0] pixel_count;
    reg [INDEX_WIDTH-1:0] prefix_index;
    wire [16:0] entry=PREFIX_DATA >> (17*prefix_index);
    wire framing_ok=(pixel_first==(pixel_count==0)) &&
        (pixel_last==(pixel_count==FRAME_PIXELS-1));
    wire active=CONFIG_OK&&!rst&&enable&&!fault;
    assign configuration_missing=!CONFIG_OK;
    assign bus_valid=active&&((state==PREFIX)||
        ((state==PIXELS)&&pixel_valid&&framing_ok));
    assign bus_dc=(state==PREFIX)?entry[16]:1'b1;
    assign bus_data=(state==PREFIX)?entry[15:0]:pixel_rgb565;
    assign pixel_ready=active&&(state==PIXELS)&&framing_ok&&bus_ready;
    always @(posedge clk)begin
        if(rst)begin
            state<=WAIT_FRAME;pixel_count<=0;prefix_index<=0;frame_done<=0;fault<=0;
        end else begin
            frame_done<=0;
            if(active)case(state)
                WAIT_FRAME:if(pixel_valid)begin
                    if(!pixel_first)fault<=1;
                    else begin prefix_index<=0;pixel_count<=0;state<=PREFIX;end
                end
                PREFIX:if(bus_ready)begin
                    if(prefix_index==PREFIX_WORDS-1)state<=PIXELS;
                    else prefix_index<=prefix_index+1'b1;
                end
                PIXELS:if(pixel_valid)begin
                    if(!framing_ok)fault<=1;
                    else if(bus_ready)begin
                        if(pixel_last)state<=DRAIN;
                        else pixel_count<=pixel_count+1'b1;
                    end
                end
                DRAIN:if(bus_idle)begin frame_done<=1;state<=WAIT_FRAME;end
                default:fault<=1;
            endcase
        end
    end
endmodule
