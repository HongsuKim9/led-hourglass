`timescale 1ns / 1ps
module tb_hourglass_raster;
    reg clk=0;always #5 clk=~clk;
    reg rst=1;
    wire active,frame_start,hold,read_en,pixel_valid,first,last,de,hs,vs,pclk;
    wire [7:0] x,px;wire [9:0] y,py;wire [12:0] addr;
    wire [15:0] pixel;wire [17:0] rgb;
    reg data=0,valid=0;
    wire safe_de,safe_hs,safe_vs,safe_pclk;wire [17:0] safe_rgb;
    reg prev_active=0,prev_image=0;
    reg [7:0] prev_x=0;reg [9:0] prev_y=0;
    reg this_active,this_image;
    reg [7:0] this_x;reg [9:0] this_y;
    integer frames=0,checked=0,cx,cy,e,m;
    real t;
    reg [15:0] expected;
    lcd_rgb_timing #(.CONFIG_CONFIRMED(1)) timing (
        .clk(clk),.rst(rst),.initialized(1'b1),.raster_active(active),.raster_frame_start(frame_start),
        .raster_x(x),.raster_y(y),.pixel_valid(pixel_valid),.pixel_rgb565(pixel),
        .pclk(pclk),.de(de),.hsync(hs),.vsync(vs),.rgb666(rgb));
    lcd_rgb_timing safe(.clk(clk),.rst(rst),.initialized(1'b1),.raster_active(),.raster_frame_start(),
        .raster_x(),.raster_y(),.pixel_valid(pixel_valid),.pixel_rgb565(pixel),
        .pclk(safe_pclk),.de(safe_de),.hsync(safe_hs),.vsync(safe_vs),.rgb666(safe_rgb));
    hourglass_display #(.SHOW_TIME(0),.RASTER_MODE(1)) display (
        .clk(clk),.rst(rst),.invalidate(1'b0),.update_event(1'b0),.scene_busy(1'b0),.scene_loading(1'b0),
        .display_hold(hold),.scene_read_en(read_en),.scene_read_addr(addr),.scene_read_ready(1'b1),
        .scene_read_valid(valid),.scene_read_data(data),.mirror(1'b0),.flight_left(11'd0),.flight_right(11'd0),
        .elapsed_updates(21'd0),.display_seconds(16'd0),.pixel_valid(pixel_valid),.pixel_ready(1'b1),
        .pixel_rgb565(pixel),.pixel_first(first),.pixel_last(last),.pixel_x(px),.pixel_y(py),.snapshot_ready(),
        .raster_active(active),.raster_frame_start(frame_start),.raster_x(x),.raster_y(y));
    always @(posedge clk)begin valid<=read_en;if(read_en)data<=(addr==0);end
    always @(posedge clk)begin
        if(rst)begin prev_active=0;prev_image=0;frames=0;end
        else begin
            if(frame_start)frames=frames+1;
            this_active=active;this_x=x;this_y=y;this_image=(frames>=2);
            expected=0;
            if(prev_active&&prev_image)begin
                cx=prev_x/5;cy=prev_y/5;e=(cy<64)?cy:127-cy;
                t=(e-36)/26.0;if(t<0)t=0;if(t>1)t=1;m=$rtoi(17*t*t*(3-2*t)+0.5);
                expected=(cx<m||cx>=36-m)?16'h0841:0;
                if(cx==0&&cy==0)expected=16'hffff;
            end
            #1;
            if(pixel_valid!==prev_active||de!==prev_active)$fatal(1,"DE/pixel pipeline alignment");
            if(prev_active)begin
                if(px!=prev_x||py!=prev_y||pixel!==expected)$fatal(1,"raster pixel mismatch %0d,%0d %h/%h",px,py,pixel,expected);
                if(rgb!=={pixel[15:11],pixel[15],pixel[10:5],pixel[4:0],pixel[4]})$fatal(1,"RGB666 mapping");
                if(prev_image)checked=checked+1;
                if(prev_image&&prev_x==179&&prev_y==639)begin
                    if(checked!=115200)$fatal(1,"frame active pixel count");
                    $display("PASS tb_hourglass_raster: full 180x640 fixed-clock frame, coherent bank, pipeline DE, RGB666 order, disabled-output guard");$finish;
                end
            end
            if(safe_de||safe_pclk||!safe_hs||!safe_vs||safe_rgb!=0)$fatal(1,"unconfirmed panel must stay parked");
            prev_active=this_active;prev_x=this_x;prev_y=this_y;prev_image=this_image;
        end
    end
    initial begin repeat(3)@(posedge clk);@(negedge clk);rst=0;end
    initial begin #5000000;$fatal(1,"raster watchdog");end
endmodule
