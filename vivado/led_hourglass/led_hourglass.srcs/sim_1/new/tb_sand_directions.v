`timescale 1ns / 1ps
module tb_sand_directions;
    localparam integer W=7,H=8,N=W*H,A=$clog2(N);
    reg clk=0;always #5 clk=!clk;
    reg rst=1,step_event=0,edit_en=0,edit_data=0,read_en=0;
    reg signed [1:0] move_x=0,move_y=0;
    reg [A-1:0] edit_addr=0,read_addr=0;
    wire busy,frame_done,read_data;
    integer x,y,i,cases;
    reg [N-1:0] expected;
    sand_grid_bram #(.WIDTH(W),.HEIGHT(H)) dut (
        .clk(clk),.rst(rst),.step_event(step_event),.move_x(move_x),.move_y(move_y),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),.busy(busy),.frame_done(frame_done)
    );
    task wait_idle;
        integer cycles;
        begin cycles=0;while(busy)begin
            @(posedge clk);#1;cycles=cycles+1;
            if(cycles>N*20+10)$fatal(1,"Scan timeout");
        end end
    endtask
    task reset;
        begin
            @(negedge clk);rst=1;step_event=0;edit_en=0;read_en=0;
            @(posedge clk);#1;
            @(negedge clk);rst=0;
            wait_idle;expected=0;
        end
    endtask
    task put;
        input integer xx,yy;
        begin
            @(negedge clk);edit_en=1;edit_addr=yy*W+xx;edit_data=1;
            @(posedge clk);#1;
            @(negedge clk);edit_en=0;
        end
    endtask
    task run_frame;
        input integer dx,dy;
        begin
            @(negedge clk);move_x=dx;move_y=dy;step_event=1;
            @(posedge clk);#1;if(!busy)$fatal(1,"No frame start");
            // Changes AFTER start must not change the latched frame vector.
            @(negedge clk);step_event=0;move_x=-dx;move_y=-dy;
            wait_idle;
            if(!frame_done)$fatal(1,"Missing frame completion");
        end
    endtask
    task check;
        begin
            for(i=0;i<N;i=i+1)begin
                @(negedge clk);read_en=1;read_addr=i;
                @(posedge clk);#1;
                if(read_data!==expected[i])$fatal(1,"Case %0d: wrong cell %0d",cases,i);
            end
            @(negedge clk);read_en=0;
        end
    endtask
    initial begin
        cases=0;
        for(y=-1;y<=1;y=y+1)for(x=-1;x<=1;x=x+1)begin
            reset;
            // Two separated grains must each move ONCE, including up/left and
            // horizontal scans. A wrong order moves one repeatedly in a frame.
            put(2,2);put(4,5);
            expected[(2+y)*W+2+x]=1;
            expected[(5+y)*W+4+x]=1;
            run_frame(x,y);check;cases=cases+1;
        end
        // A stationary triangular pile blocks the primary rightward move.
        // With the second frame's tie order, the test grain slides UP-right.
        // Row-major scanning would revisit it and move it again along the slope.
        reset;run_frame(1,0);
        for(x=2;x<W;x=x+1)for(y=0;y<H;y=y+1)
            if(y>=3-(x-2)&&y<=3+(x-2))begin put(x,y);expected[y*W+x]=1;end
        put(1,3);expected[2*W+2]=1;
        run_frame(1,0);check;cases=cases+1;
        // At the rightmost boundary, no candidate may wrap into the next row.
        reset;put(W-1,3);expected[3*W+W-1]=1;
        run_frame(1,0);check;
        // A full grid never changes, regardless of direction.
        reset;
        for(i=0;i<N;i=i+1)begin
            @(negedge clk);edit_en=1;edit_addr=i;edit_data=1;
            @(posedge clk);#1;
        end
        @(negedge clk);edit_en=0;expected={N{1'b1}};
        run_frame(-1,-1);check;
        $display("PASS: 8 directions plus zero, one move per grain, frame-vector latch, boundary and full grid");
        $finish;
    end
    initial begin #1000000;$fatal(1,"Watchdog timeout");end
endmodule
