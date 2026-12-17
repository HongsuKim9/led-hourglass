`timescale 1ns / 1ps
module tb_qmi8658_control;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,bus_ready=1,bus_done=0,bus_error=0,rx_valid=0;
    reg [3:0] rx_index=0;reg [7:0] rx_data=0;
    wire command_valid,initialized,error,valid;
    wire [6:0] address;wire [7:0] reg_addr,wdata;wire [3:0] length;
    wire signed [15:0] ax,ay,az,gx,gy,gz;
    reg pending=0,fail_transaction=0,force_error=0;
    reg [3:0] saved_length,index;
    reg [7:0] saved_reg;
    integer writes=0,bursts=0,samples=0;
    qmi8658_control #(.CLOCK_HZ(1000),.BOOT_CYCLES(3),.RETRY_CYCLES(10),.POLL_CYCLES(3),.LOCK_DELAY_CYCLES(2)) dut (
        .clk(clk),.rst(rst),.bus_ready(bus_ready),.bus_done(bus_done),.bus_error(bus_error),
        .rx_valid(rx_valid),.rx_index(rx_index),.rx_data(rx_data),.command_valid(command_valid),
        .address(address),.register_addr(reg_addr),.write_data(wdata),.read_length(length),
        .initialized(initialized),.error(error),.sample_valid(valid),.ax(ax),.ay(ay),.az(az),
        .gyro_x(gx),.gyro_y(gy),.gyro_z(gz));
    function [7:0] payload;
        input [3:0] n;
        begin case(n)
            0:payload=8'h34;1:payload=8'h12;2:payload=8'hfe;3:payload=8'hff;
            4:payload=0;5:payload=8'h40;6:payload=2;7:payload=1;
            8:payload=0;9:payload=8'h80;10:payload=8'hff;default:payload=8'h7f;
        endcase end
    endfunction
    always @(posedge clk)begin
        bus_done<=0;rx_valid<=0;
        if(!rst)begin
            if(command_valid)begin
                pending<=1;bus_ready<=0;index<=0;saved_length<=length;saved_reg<=reg_addr;
                fail_transaction<=(address==7'h6b)||force_error;
                if(length==0)begin
                    case(writes)
                        0:if(reg_addr!=8'h60||wdata!=8'hb0)$fatal(1,"soft reset profile");
                        1:if(reg_addr!=8'h08||wdata!=0)$fatal(1,"disable profile");
                        2:if(reg_addr!=8'h02||wdata!=8'h40)$fatal(1,"little endian/autoincrement");
                        3:if(reg_addr!=8'h03||wdata!=6)$fatal(1,"accel profile");
                        4:if(reg_addr!=8'h04||wdata!=8'h56)$fatal(1,"gyro profile");
                        5:if(reg_addr!=8'h0b||wdata!=1)$fatal(1,"AHB argument");
                        6:if(reg_addr!=8'h0a||wdata!=8'h12)$fatal(1,"AHB command");
                        7:if(reg_addr!=8'h08||wdata!=8'h83)$fatal(1,"locked sensor enable");
                    endcase
                    writes=writes+1;
                end
                if(reg_addr==8'hb5)begin if(length!=12)$fatal(1,"coherent burst length");bursts=bursts+1;end
            end else if(pending)begin
                if(!fail_transaction&&index<saved_length)begin
                    rx_valid<=1;rx_index<=index;
                    if(saved_reg==0)rx_data<=5;
                    else if(saved_reg==8'h2d)rx_data<=(writes<8)?8'h80:8'h03;
                    else rx_data<=payload(index);
                    index<=index+1'b1;
                end else begin pending<=0;bus_done<=1;bus_error<=fail_transaction;bus_ready<=1;end
            end
            if(valid)begin
                samples=samples+1;
                if(bursts<6||ax!=16'h1234||ay!=-2||az!=16384||gx!=258||gy!=-32768||gz!=32767)
                    $fatal(1,"atomic signed 6-axis publication or warmup");
            end
        end
    end
    initial begin
        repeat(3)@(posedge clk);@(negedge clk);rst=0;
        wait(samples==2);@(negedge clk);force_error=1;
        wait(error);#1;
        if(initialized||valid)$fatal(1,"error must invalidate sensor");
        $display("PASS tb_qmi8658_control: address probing, reset/config, AHB handshake, locked burst, endian, warmup, error invalidation");$finish;
    end
    initial begin #1000000;$fatal(1,"QMI control watchdog");end
endmodule
