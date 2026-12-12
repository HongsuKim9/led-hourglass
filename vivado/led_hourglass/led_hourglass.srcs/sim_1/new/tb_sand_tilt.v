`timescale 1ns / 1ps
module tb_sand_tilt;
    localparam integer W=16,H=16,N=W*H,A=$clog2(N);
    reg clk=0;always #5 clk=!clk;
    reg rst=1,edit_en=0,edit_data=0,read_en=0;
    reg signed [9:0] gx=0,gy=0;
    reg [A-1:0] edit_addr=0,read_addr=0;
    wire read_data,busy,frame_start,frame_done;
    integer completed=0,i;
    sand_animation #(.WIDTH(W),.HEIGHT(H),.VESSEL_WALLS(0),.CYCLES_PER_FRAME(4096)) dut (
        .clk(clk),.rst(rst),.gx(gx),.gy(gy),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),
        .busy(busy),.frame_start(frame_start),.frame_done(frame_done)
    );
    always @(posedge clk)begin #1;if(frame_done)completed=completed+1;end
    task test_vector;
        input signed [9:0] test_x,test_y;
        input integer expected_x,expected_y;
        integer base;
        begin
            @(negedge clk);rst=1;edit_en=0;read_en=0;gx=test_x;gy=test_y;
            @(posedge clk);#2;
            @(negedge clk);rst=0;
            while(busy)begin @(posedge clk);#2;end
            @(negedge clk);edit_en=1;edit_addr=8*W+8;edit_data=1;
            @(posedge clk);#2;base=completed;
            @(negedge clk);edit_en=0;
            while(completed<base+4)begin @(posedge clk);#2;end
            // Block future frames with a harmless write to an empty corner.
            @(negedge clk);edit_en=1;edit_addr=0;edit_data=0;
            for(i=0;i<N;i=i+1)begin
                read_en=1;read_addr=i;
                @(posedge clk);#2;
                if(read_data!==(i==expected_y*W+expected_x))
                    $fatal(1,"gx=%0d gy=%0d cell %0d: expected grain at (%0d,%0d)",test_x,test_y,i,expected_x,expected_y);
                @(negedge clk);
            end
            read_en=0;
        end
    endtask
    initial begin
        test_vector(64,256,9,12);
        test_vector(256,64,12,9);
        test_vector(-64,-256,7,4);
        test_vector(-256,-64,4,7);
        test_vector(181,181,10,10);
        test_vector(-181,181,6,10);
        test_vector(0,0,8,8);
        $display("PASS: gx/gy through rate accumulator and BRAM, fractional tilt, up/left, diagonals and zero");
        $finish;
    end
    initial begin #2000000;$fatal(1,"Watchdog timeout");end
endmodule
