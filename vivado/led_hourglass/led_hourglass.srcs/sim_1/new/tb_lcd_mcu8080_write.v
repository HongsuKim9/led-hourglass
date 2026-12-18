`timescale 1ns / 1ps
module tb_lcd_mcu8080_write;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,enable=0,valid=0,dc=0;
    reg [15:0] data=0;
    wire ready,idle,cs,wr,rd,rs;
    wire [15:0] db;
    wire safe_ready,safe_cs,safe_wr,safe_rd,safe_rs;
    wire [15:0] safe_db;
    reg [16:0] expected[0:63];
    integer accepted=0,written=0,i;
    time asserted_at,low_at,write_at;
    lcd_mcu8080_write #(.CONFIG_CONFIRMED(1),.SETUP_CYCLES(2),.LOW_CYCLES(3),.HOLD_CYCLES(2)) dut(
        .clk(clk),.rst(rst),.enable(enable),.valid(valid),.ready(ready),.dc(dc),.data(data),
        .idle(idle),.cs_n(cs),.wr_n(wr),.rd_n(rd),.rs(rs),.db(db));
    lcd_mcu8080_write safe(.clk(clk),.rst(rst),.enable(1'b1),.valid(1'b1),.ready(safe_ready),
        .dc(1'b1),.data(16'hffff),.idle(),.cs_n(safe_cs),.wr_n(safe_wr),.rd_n(safe_rd),.rs(safe_rs),.db(safe_db));
    always @(posedge clk)begin
        if(!rst&&valid&&ready)begin expected[accepted]={dc,data};accepted=accepted+1;end
        #1;
        if(!rst)begin
            if(safe_ready||!safe_cs||!safe_wr||!safe_rd||safe_rs||safe_db!==0)$fatal(1,"unconfirmed bus active");
            if(!rd)$fatal(1,"read strobe must remain inactive");
        end
    end
    always @(negedge cs)if(!rst)asserted_at=$time;
    always @(negedge wr)if(!rst)begin
        if(cs||$time-asserted_at<20)$fatal(1,"setup interval");
        low_at=$time;
    end
    always @(posedge wr)if(!rst&&!cs)begin
        if($time-low_at!=30||written>=accepted)$fatal(1,"write pulse or unsolicited word");
        if({rs,db}!==expected[written])$fatal(1,"word mismatch %0d",written);
        written=written+1;write_at=$time;
    end
    always @(posedge cs)if(!rst&&written>0)begin
        if($time-write_at<20)$fatal(1,"hold interval");
    end
    // db/rs must not change between setup and CS release.
    always @(negedge clk)if(!rst&&!cs)begin
        if({rs,db}!==expected[accepted-1])$fatal(1,"bus data changed while busy");
    end
    initial begin
        repeat(3)@(negedge clk);rst=0;
        repeat(2)@(negedge clk);
        if(ready)$fatal(1,"disabled acceptance");
        enable=1;
        for(i=0;i<32;i=i+1)begin
            @(negedge clk);valid=1;data=16'h1234^(i*197);dc=i%2;
            @(posedge clk);while(!ready)@(posedge clk);
            @(negedge clk);valid=0;
            // Disable after acceptance: the in-flight write must finish.
            if(i%3==0)enable=0;
            wait(idle);@(negedge clk);enable=1;
            repeat(i%4)@(negedge clk);
        end
        wait(idle);repeat(3)@(negedge clk);
        if(written!=32||accepted!=32)$fatal(1,"lost or duplicate words");
        rst=1;@(negedge clk);rst=0;
        if(!cs||!wr||db!==0)$fatal(1,"reset parking");
        $display("PASS tb_lcd_mcu8080_write: 32 command/data writes, setup/low/hold, enable drain, reset and default guard");$finish;
    end
    initial begin #100000;$fatal(1,"bus watchdog");end
endmodule
