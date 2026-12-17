`timescale 1ns / 1ps
module tb_hourglass_display;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,invalidate=0,update_event=0,loading=1,scene_busy=0,pattern=0,mirror=0;
    wire hold,read_en,read_ready;
    wire [12:0] read_addr;
    reg read_valid=0,read_data=0;
    reg [10:0] left=1,right=0;
    reg [20:0] elapsed=0;
    wire valid,first,last;
    wire [15:0] rgb;
    wire [7:0] x;wire [9:0] y;
    reg ready=1;
    integer count=0,frame=0,cycles=0,lx,ly,address,e,m,cx,cy;
    real t;
    reg [15:0] expected;
    reg old_stall=0;
    reg [35:0] held;
    assign read_ready=!loading&&!scene_busy;
    hourglass_display #(.SHOW_TIME(0)) dut (
        .clk(clk),.rst(rst),.invalidate(invalidate),.update_event(update_event),
        .scene_busy(scene_busy),.scene_loading(loading),.display_hold(hold),
        .scene_read_en(read_en),.scene_read_addr(read_addr),.scene_read_ready(read_ready),
        .scene_read_valid(read_valid),.scene_read_data(read_data),.mirror(mirror),
        .flight_left(left),.flight_right(right),.elapsed_updates(elapsed),.display_seconds(16'd300),
        .pixel_valid(valid),.pixel_ready(ready),.pixel_rgb565(rgb),.pixel_first(first),.pixel_last(last),
        .pixel_x(x),.pixel_y(y),.snapshot_ready());
    always @(posedge clk)begin
        read_valid<=read_en&&read_ready;
        if(read_en&&read_ready)begin
            if(!hold)$fatal(1,"snapshot read without ownership");
            read_data<=pattern?(read_addr==4607):(read_addr==0);
        end
        if(!rst)begin
            if(old_stall&&{rgb,first,last,x,y}!==held)$fatal(1,"pixel changed under backpressure");
            old_stall=valid&&!ready;held={rgb,first,last,x,y};
            if(valid&&ready)begin
                if(x!=count%180||y!=count/180||first!==(count==0)||last!==(count==115199))$fatal(1,"pixel order/flags");
                lx=frame?179-x:x;ly=frame?639-y:y;cx=lx/5;cy=ly/5;address=cy*36+cx;
                e=(cy<64)?cy:127-cy;t=(e-36)/26.0;if(t<0)t=0;if(t>1)t=1;
                m=$rtoi(17*t*t*(3-2*t)+0.5);
                expected=(cx<m||cx>=36-m)?16'h0841:16'h0000;
                if((!frame&&address==0)||(frame&&address==4607)||
                   (!frame&&cx==17&&cy==62)||(frame&&cx==18&&cy==64))expected=16'hffff;
                if(rgb!==expected)$fatal(1,"frame %0d pixel %0d RGB mismatch %h/%h",frame,count,rgb,expected);
                if(count==1024&&frame==0)begin pattern<=1;mirror<=1;left<=0;right<=1;elapsed<=2;update_event<=1;end
                else update_event<=0;
                if(count==115199)begin count=0;frame=frame+1;end else count=count+1;
                if(frame==2)begin
                    $display("PASS tb_hourglass_display: two full 180x640 frames, coherent banks, rotation, transport glyphs, backpressure");$finish;
                end
            end
        end
    end
    always @(negedge clk)begin cycles=cycles+1;ready=(cycles%7!=0)&&(cycles%7!=1);end
    initial begin repeat(3)@(posedge clk);@(negedge clk);rst=0;loading=0;end
    initial begin #20000000;$fatal(1,"display watchdog");end
endmodule
