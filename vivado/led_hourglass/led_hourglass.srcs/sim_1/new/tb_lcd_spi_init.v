`timescale 1ns / 1ps
module tb_lcd_spi_init;
    reg clk=0;always #5 clk=~clk;
    reg rst=1;
    wire power,reset_n,light,cs,sck,sda,initialized,error,missing;
    wire safe_power,safe_light,safe_reset,safe_init,safe_missing;
    reg [8:0] word=0;
    integer bits=0,words=0,cycles=0,initialized_at=-1;
    lcd_spi_init #(.CLOCK_HZ(10000),.SPI_HZ(1000),.CONFIG_CONFIRMED(1),.PROFILE_WORDS(4),
        .PROFILE_DATA({32'h80000000,32'h40000002,32'h000001a5,32'h20000055}),
        .POWER_WAIT_CYCLES(3),.RESET_LOW_CYCLES(2),.RESET_WAIT_CYCLES(4),.BACKLIGHT_WAIT_CYCLES(20)) dut (
        .clk(clk),.rst(rst),.power_en(power),.reset_n(reset_n),.backlight_en(light),
        .cs_n(cs),.sck(sck),.sda(sda),.initialized(initialized),.error(error),.configuration_missing(missing));
    lcd_spi_init safe(.clk(clk),.rst(rst),.power_en(safe_power),.reset_n(safe_reset),.backlight_en(safe_light),
        .cs_n(),.sck(),.sda(),.initialized(safe_init),.error(),.configuration_missing(safe_missing));
    always @(posedge sck)if(!cs)begin
        word={word[7:0],sda};bits=bits+1;
        if(bits==9)begin
            if(words==0&&word!=9'h055)$fatal(1,"first raw SPI word");
            if(words==1&&word!=9'h1a5)$fatal(1,"second raw SPI word");
            bits=0;words=words+1;
        end
    end
    always @(posedge clk)begin
        cycles=cycles+1;#1;
        if(!rst)begin
            if(safe_power||safe_light||safe_reset||safe_init||!safe_missing)$fatal(1,"missing profile must stay parked");
            if(reset_n&&!power)$fatal(1,"power/reset order");
            if(initialized&&initialized_at<0)initialized_at=cycles;
            if(light)begin
                if(!initialized||cycles-initialized_at<20||words!=2||error||missing)$fatal(1,"init/backlight sequence");
                $display("PASS tb_lcd_spi_init: raw 9-bit profile, CS hold, delays, power/reset/backlight ordering, missing-profile guard");$finish;
            end
        end
    end
    initial begin repeat(3)@(posedge clk);@(negedge clk);rst=0;end
    initial begin #100000;$fatal(1,"SPI init watchdog");end
endmodule
