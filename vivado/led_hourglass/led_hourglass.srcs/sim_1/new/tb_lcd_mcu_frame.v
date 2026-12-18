`timescale 1ns / 1ps
module tb_lcd_mcu_frame;
    reg clk=0;always #5 clk=~clk;
    localparam N=180*640;
    // Deliberately synthetic words: NOT a real LCD command sequence.
    localparam [33:0] PREFIX={17'h11234,17'h000a5};
    reg rst=1,enable=0,pv=0,pfirst=0,plast=0;
    reg [15:0] rgb=0;
    wire pr,bv,bdc,br,bi,done,fault,missing,cs,wr,rs;
    wire [15:0] bd,db;
    wire safe_valid,safe_ready,safe_missing;
    integer frame=0,pos=0,writes=0,completed=0,seed=0,i;
    function [15:0] pattern;
        input integer index,which;
        begin pattern=(index*37)^(which*16'h5a5a);end
    endfunction
    lcd_mcu_frame #(.CONFIG_CONFIRMED(1),.PREFIX_CAPACITY(2),.PREFIX_WORDS(2),.PREFIX_DATA(PREFIX)) dut(
        .clk(clk),.rst(rst),.enable(enable),.pixel_valid(pv),.pixel_first(pfirst),.pixel_last(plast),
        .pixel_rgb565(rgb),.pixel_ready(pr),.bus_valid(bv),.bus_dc(bdc),.bus_data(bd),
        .bus_ready(br),.bus_idle(bi),.frame_done(done),.fault(fault),.configuration_missing(missing));
    lcd_mcu8080_write #(.CONFIG_CONFIRMED(1)) writer(.clk(clk),.rst(rst),.enable(enable),.valid(bv),
        .ready(br),.dc(bdc),.data(bd),.idle(bi),.cs_n(cs),.wr_n(wr),.rd_n(),.rs(rs),.db(db));
    lcd_mcu_frame safe(.clk(clk),.rst(rst),.enable(1'b1),.pixel_valid(pv),.pixel_first(pfirst),.pixel_last(plast),
        .pixel_rgb565(rgb),.pixel_ready(safe_ready),.bus_valid(safe_valid),.bus_dc(),.bus_data(),
        .bus_ready(1'b1),.bus_idle(1'b1),.frame_done(),.fault(),.configuration_missing(safe_missing));
    always @(posedge wr)if(!rst&&!cs)begin
        if(frame<2)begin
            if(pos==0)begin if(rs||db!==16'h00a5)$fatal(1,"prefix command");end
            else if(pos==1)begin if(!rs||db!==16'h1234)$fatal(1,"prefix data");end
            else if(!rs||db!==pattern(pos-2,frame))$fatal(1,"pixel/order %0d %0d",frame,pos);
            pos=pos+1;
            if(pos==N+2)begin frame=frame+1;pos=0;end
        end
        writes=writes+1;
    end
    always @(posedge clk)begin
        #1;
        if(!rst)begin
            if(safe_valid||safe_ready||!safe_missing)$fatal(1,"empty profile guard");
            if(done)begin
                if(!bi||writes!=(completed+1)*(N+2))$fatal(1,"premature frame completion");
                completed=completed+1;
            end
        end
    end
    task send_pixel;
        input integer index,which;
        begin
            @(negedge clk);pv=1;pfirst=(index==0);plast=(index==N-1);rgb=pattern(index,which);
            @(posedge clk);while(!pr)@(posedge clk);
            @(negedge clk);pv=0;
        end
    endtask
    initial begin
        repeat(3)@(negedge clk);rst=0;enable=1;
        for(seed=0;seed<2;seed=seed+1)begin
            for(i=0;i<N;i=i+1)begin
                send_pixel(i,seed);
                if(i%317==0)repeat(3)@(negedge clk);
                if(i==100)begin
                    enable=0;repeat(7)@(negedge clk);enable=1;
                end
            end
            wait(completed==seed+1);
        end
        if(fault||missing||writes!=2*(N+2))$fatal(1,"frame result");
        // Truncated frame: block the malformed first pixel before transmission.
        @(negedge clk);pv=1;pfirst=1;plast=1;rgb=16'hbeef;
        wait(fault);repeat(8)@(negedge clk);
        if(pr||bv||writes!=2*(N+2)+2)$fatal(1,"bad last marker not blocked");
        rst=1;pv=0;repeat(2)@(negedge clk);rst=0;
        @(negedge clk);pv=1;pfirst=0;plast=0;
        wait(fault);@(negedge clk);
        if(pr||bv)$fatal(1,"missing first marker");
        $display("PASS tb_lcd_mcu_frame: two full 180x640 frames, synthetic prefixes, stalls, drain, malformed markers, reset and missing-profile guard");$finish;
    end
    initial begin #30000000;$fatal(1,"frame watchdog");end
endmodule
