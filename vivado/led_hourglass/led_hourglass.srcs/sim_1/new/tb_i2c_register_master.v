`timescale 1ns / 1ps
module tb_i2c_register_master;
    reg clk=0;always #5 clk=~clk;
    reg rst=1,start=0;
    reg [7:0] reg_addr=3,wdata=6;
    reg [3:0] length=0;
    tri1 scl,sda;
    reg slave_low=0,stretch_low=0;
    assign sda=slave_low?1'b0:1'bz;
    assign scl=stretch_low?1'b0:1'bz;
    wire busy,done,error,rx_valid;wire [3:0] rx_index;wire [7:0] rx_data;
    reg [7:0] byte_in,received[0:2];
    integer i;
    i2c_register_master #(.CLOCK_HZ(10000),.I2C_HZ(1000),.TIMEOUT_CYCLES(1000)) dut (
        .clk(clk),.rst(rst),.start(start),.address(7'h6b),.register_addr(reg_addr),
        .write_data(wdata),.read_length(length),.scl(scl),.sda(sda),.busy(busy),
        .done(done),.error(error),.rx_valid(rx_valid),.rx_index(rx_index),.rx_data(rx_data));
    always @(posedge clk)if(rx_valid)received[rx_index]<=rx_data;
    task wait_start;
        begin @(negedge sda);while(scl!==1)@(negedge sda);end
    endtask
    task wait_stop;
        begin @(posedge sda);while(scl!==1)@(posedge sda);end
    endtask
    task get_byte;
        integer bitnum;
        begin for(bitnum=7;bitnum>=0;bitnum=bitnum-1)begin @(posedge scl);byte_in[bitnum]=sda;end end
    endtask
    task ack;
        input stretch;
        begin
            @(negedge scl);slave_low=1;
            if(stretch)begin stretch_low=1;repeat(20)@(posedge clk);stretch_low=0;end
            @(posedge scl);@(negedge scl);slave_low=0;
        end
    endtask
    task send_byte;
        input [7:0] data;
        input expected_ack;
        integer bitnum;
        begin
            for(bitnum=7;bitnum>=0;bitnum=bitnum-1)begin slave_low=!data[bitnum];@(posedge scl);@(negedge scl);end
            slave_low=0;@(posedge scl);if(sda!==expected_ack)$fatal(1,"master ACK/NACK");@(negedge scl);
        end
    endtask
    task request;
        begin
            @(negedge clk);start=1;@(negedge clk);start=0;
            while(!done)begin @(posedge clk);#1;end
        end
    endtask
    initial begin
        wait_start;get_byte;if(byte_in!=8'hd6)$fatal(1,"write address");ack(1);
        get_byte;if(byte_in!=3)$fatal(1,"register address");ack(0);
        get_byte;if(byte_in!=6)$fatal(1,"write data");ack(0);wait_stop;
        wait_start;get_byte;if(byte_in!=8'hd6)$fatal(1,"burst address");ack(0);
        get_byte;if(byte_in!=8'hb5)$fatal(1,"burst register");ack(0);
        wait_start;get_byte;if(byte_in!=8'hd7)$fatal(1,"repeated start read address");ack(0);
        send_byte(8'h34,0);send_byte(8'hfe,0);send_byte(8'h80,1);wait_stop;
        wait_start;get_byte;wait_stop; // Deliberately leave address unacknowledged.
    end
    initial begin
        repeat(3)@(posedge clk);@(negedge clk);rst=0;
        request;if(error)$fatal(1,"write with stretch failed");
        @(negedge clk);reg_addr=8'hb5;length=3;
        request;if(error||received[0]!=8'h34||received[1]!=8'hfe||received[2]!=8'h80)$fatal(1,"burst contents");
        request;if(!error)$fatal(1,"missing NACK error");
        @(negedge clk);stretch_low=1;
        request;if(!error||busy||sda!==1)$fatal(1,"stuck SCL timeout/release");
        stretch_low=0;
        $display("PASS tb_i2c_register_master: write, repeated-START burst, ACK/NACK, clock stretch, stuck-bus timeout");$finish;
    end
    initial begin #1000000;$fatal(1,"I2C watchdog");end
endmodule
