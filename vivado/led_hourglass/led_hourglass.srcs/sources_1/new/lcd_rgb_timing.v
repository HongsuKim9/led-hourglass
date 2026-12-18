`timescale 1ns / 1ps
// LEGACY RGB experiment from seller chat, NOT the supplied 30-pin SPI/MCU PDF.
// Provisional 230x656 raster, not a factory-confirmed operating mode.
// 60 Hz needs 9.0528 MHz clk. At 12 MHz this geometry is about 79.53 Hz.
// Outputs remain parked unless both CONFIG_CONFIRMED and initialized are true.
module lcd_rgb_timing #(
    parameter integer H_ACTIVE=180,V_ACTIVE=640,
    parameter integer H_SYNC=10,H_BACK=20,H_FRONT=20,V_SYNC=2,V_BACK=10,V_FRONT=4,
    parameter integer HS_ACTIVE_HIGH=0,VS_ACTIVE_HIGH=0,DE_ACTIVE_HIGH=1,
    parameter integer PCLK_INVERT=1,CONFIG_CONFIRMED=0
)(
    input wire clk,rst,initialized,
    output wire raster_active,raster_frame_start,
    output wire [7:0] raster_x,
    output wire [9:0] raster_y,
    input wire pixel_valid,
    input wire [15:0] pixel_rgb565,
    output wire pclk,de,hsync,vsync,
    output wire [17:0] rgb666
);
    localparam HT=H_ACTIVE+H_SYNC+H_BACK+H_FRONT,VT=V_ACTIVE+V_SYNC+V_BACK+V_FRONT;
    reg [$clog2(HT)-1:0] h;
    reg [$clog2(VT)-1:0] v;
    reg [1:0] hs_pipe,vs_pipe;
    wire enabled=CONFIG_CONFIRMED&&initialized&&!rst;
    wire raw_hs=(h<H_SYNC)?HS_ACTIVE_HIGH:!HS_ACTIVE_HIGH;
    wire raw_vs=(v<V_SYNC)?VS_ACTIVE_HIGH:!VS_ACTIVE_HIGH;
    assign raster_active=(h>=H_SYNC+H_BACK)&&(h<H_SYNC+H_BACK+H_ACTIVE)&&
        (v>=V_SYNC+V_BACK)&&(v<V_SYNC+V_BACK+V_ACTIVE);
    assign raster_frame_start=(h==0)&&(v==0);
    assign raster_x=raster_active?h-H_SYNC-H_BACK:0;
    assign raster_y=raster_active?v-V_SYNC-V_BACK:0;
    assign pclk=enabled?(PCLK_INVERT?!clk:clk):1'b0;
    assign de=enabled?(pixel_valid?DE_ACTIVE_HIGH:!DE_ACTIVE_HIGH):!DE_ACTIVE_HIGH;
    assign hsync=enabled?hs_pipe[1]:!HS_ACTIVE_HIGH;
    assign vsync=enabled?vs_pipe[1]:!VS_ACTIVE_HIGH;
    // Seller mapping: DB[17:12]=R, DB[11:6]=G, DB[5:0]=B.
    assign rgb666=(enabled&&pixel_valid)?
        {pixel_rgb565[15:11],pixel_rgb565[15],pixel_rgb565[10:5],pixel_rgb565[4:0],pixel_rgb565[4]}:18'b0;
    always @(posedge clk)begin
        if(rst)begin h<=0;v<=0;hs_pipe<={2{!HS_ACTIVE_HIGH}};vs_pipe<={2{!VS_ACTIVE_HIGH}};end
        else begin
            hs_pipe<={hs_pipe[0],raw_hs};vs_pipe<={vs_pipe[0],raw_vs};
            if(h==HT-1)begin h<=0;if(v==VT-1)v<=0;else v<=v+1'b1;end
            else h<=h+1'b1;
        end
    end
endmodule
