`timescale 1ns / 1ps
module tb_hourglass_rgb_guard;
    reg clk=0;always #5 clk=~clk;
    reg rst=0;
    tri1 scl,sda;
    wire [17:0] rgb;
    wire pclk,de,hs,vs,reset_n,cs,sck,mosi,power,light,missing,fault;
    wire [2:0] state;
    integer i;
    hourglass_rgb_top #(.STARTUP_RESET_CYCLES(16)) dut (
        .clk(clk),.rst(rst),.setting_button(1'b0),.imu_scl(scl),.imu_sda(sda),
        .lcd_rgb(rgb),.lcd_pclk(pclk),.lcd_de(de),.lcd_hsync(hs),.lcd_vsync(vs),
        .lcd_reset_n(reset_n),.lcd_cs_n(cs),.lcd_sck(sck),.lcd_sda(mosi),
        .panel_power_en(power),.backlight_en(light),.configuration_missing(missing),
        .state(state),.set_seconds(),.remaining_seconds(),.fault(fault),.imu_error(),.pose_valid());
    initial begin
        for(i=0;i<11000;i=i+1)begin
            @(posedge clk);#1;
            if(i<15&&!dut.core_rst)$fatal(1,"startup reset released early");
            if(i>16&&dut.core_rst)$fatal(1,"startup reset never released");
            if(!missing||rgb!=0||pclk||de||!hs||!vs||power||light||reset_n||!cs||sck||mosi)
                $fatal(1,"unconfirmed physical panel outputs activated");
            if(fault)$fatal(1,"startup core fault");
        end
        if(state!=0)$fatal(1,"must wait for a real valid IMU reference");
        $display("PASS tb_hourglass_rgb_guard: power-on reset without button, full default top, missing sensor wait, disabled unconfirmed panel");$finish;
    end
endmodule
