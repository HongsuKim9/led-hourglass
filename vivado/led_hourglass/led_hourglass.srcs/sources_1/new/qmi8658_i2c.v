`timescale 1ns / 1ps
module qmi8658_i2c #(
    parameter integer CLOCK_HZ=12000000,I2C_HZ=100000
)(
    input wire clk,rst,
    inout wire scl,sda,
    output wire initialized,error,sample_valid,
    output wire signed [15:0] ax,ay,az,gyro_x,gyro_y,gyro_z
);
    wire command_valid,busy,bus_done,bus_error,rx_valid;
    wire [6:0] address;
    wire [7:0] register_addr,write_data,rx_data;
    wire [3:0] read_length,rx_index;
    qmi8658_control #(.CLOCK_HZ(CLOCK_HZ)) control (
        .clk(clk),.rst(rst),.bus_ready(!busy),.bus_done(bus_done),.bus_error(bus_error),
        .rx_valid(rx_valid),.rx_index(rx_index),.rx_data(rx_data),.command_valid(command_valid),
        .address(address),.register_addr(register_addr),.write_data(write_data),.read_length(read_length),
        .initialized(initialized),.error(error),.sample_valid(sample_valid),
        .ax(ax),.ay(ay),.az(az),.gyro_x(gyro_x),.gyro_y(gyro_y),.gyro_z(gyro_z));
    i2c_register_master #(.CLOCK_HZ(CLOCK_HZ),.I2C_HZ(I2C_HZ)) master (
        .clk(clk),.rst(rst),.start(command_valid),.address(address),.register_addr(register_addr),
        .write_data(write_data),.read_length(read_length),.scl(scl),.sda(sda),
        .busy(busy),.done(bus_done),.error(bus_error),.rx_valid(rx_valid),.rx_index(rx_index),.rx_data(rx_data));
endmodule
