`timescale 1ns / 1ps
module tb_sand_vessel;
    localparam integer W=36,H=128,N=W*H,A=$clog2(N);
    reg clk=0; always #5 clk=!clk;
    reg rst=1,step_event=0,edit_en=0,edit_data=0,read_en=0;
    reg signed [1:0] move_y=1;
    reg [A-1:0] edit_addr=0,read_addr=0;
    reg [A-1:0] mask_addr;
    wire read_data,read_wall,busy,frame_done,mask_wall;
    reg [N-1:0] expected;
    reg prefer=0;
    integer i,f,x,y,total,bottom;
    sand_grid_bram #(.VESSEL_WALLS(1)) dut (
        .clk(clk),.rst(rst),.step_event(step_event),
        .move_x(2'sd0),.move_y(move_y),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),
        .read_wall(read_wall),.busy(busy),.frame_done(frame_done)
    );
    hourglass_mask shape (.cell_addr(mask_addr),.is_wall(mask_wall));

    // Independent reference: the same smoothstep formula as the approved visual,
    // not the RTL lookup table. Coordinates are in the native 36x128 grid.
    function wall;
        input integer address;
        integer xx,yy,edge_row,m;
        real t;
        begin
            xx=address%W; yy=address/W;
            if(yy<64) edge_row=yy; else edge_row=127-yy;
            if(edge_row<=36) m=0;
            else begin
                t=(edge_row-36)/26.0;
                if(t>1.0) t=1.0;
                m=$rtoi(17*t*t*(3-2*t)+0.5);
            end
            wall=(xx<m)||(xx>=W-m);
        end
    endfunction
    task wait_idle;
        integer cycles;
        begin
            cycles=0;
            while(busy) begin
                @(posedge clk); #1; cycles=cycles+1;
                if(cycles>N*20) $fatal(1,"Frame timeout");
            end
        end
    endtask
    task check_grid;
        integer k;
        begin
            total=0; bottom=0;
            for(k=0;k<N;k=k+1) begin
                @(negedge clk); read_en=1; read_addr=k;
                @(posedge clk); #1;
                if(read_wall !== wall(k)) $fatal(1,"Wall read mismatch at %0d",k);
                if(read_data !== expected[k]) $fatal(1,"Sand mismatch at frame %0d cell %0d",f,k);
                if(read_data && read_wall) $fatal(1,"Sand inside wall");
                if(read_data) begin total=total+1; if(k>=N/2) bottom=bottom+1; end
            end
            @(negedge clk); read_en=0;
        end
    endtask
    task model_frame;
        integer k,index,target,xx,left,right,down;
        begin
            prefer=!prefer;
            for(index=N-1;index>=0;index=index-1) begin
                if(move_y<0) k=(H-1-index/W)*W+index%W;
                else k=index;
                if(expected[k] && ((move_y>0 && k<N-W)||(move_y<0 && k>=W))) begin
                target=k; xx=k%W;
                if(move_y<0) down=k-W;else down=k+W;
                left=down-1; right=down+1;
                if(!expected[down]&&!wall(down)) target=down;
                else if(prefer) begin
                    if(xx<W-1&&!expected[right]&&!wall(right)) target=right;
                    else if(xx>0&&!expected[left]&&!wall(left)) target=left;
                end else begin
                    if(xx>0&&!expected[left]&&!wall(left)) target=left;
                    else if(xx<W-1&&!expected[right]&&!wall(right)) target=right;
                end
                if(target!=k) begin expected[k]=0; expected[target]=1; end
                end
            end
        end
    endtask
    initial begin
        expected=0; f=0;
        // Verify every mask address against the floating-point curve formula.
        for(i=0;i<N;i=i+1) begin
            mask_addr=i; #1;
            if(mask_wall !== wall(i)) $fatal(1,"Outline differs from prototype at %0d",i);
        end
        @(negedge clk); rst=0;
        wait_idle; check_grid;
        // Wall writes must be rejected even when simultaneously reading elsewhere.
        @(negedge clk); edit_en=1;edit_addr=60*W;edit_data=1;read_en=1;read_addr=0;
        @(posedge clk); #1;
        @(negedge clk); edit_en=0;read_addr=60*W;
        @(posedge clk); #1;
        if(read_data!==0||read_wall!==1) $fatal(1,"Wall write was accepted");
        @(negedge clk);read_en=0;
        for(y=24;y<36;y=y+1)for(x=14;x<22;x=x+1) begin
            i=y*W+x;expected[i]=1;
            @(negedge clk);edit_en=1;edit_addr=i;edit_data=1;
            @(posedge clk);#1;
        end
        @(negedge clk);edit_en=0;
        for(f=0;f<170;f=f+1) begin
            model_frame;
            @(negedge clk);step_event=1;
            @(negedge clk);step_event=0;
            wait_idle;
            if(!frame_done) $fatal(1,"No frame completion");
            // Sample complete snapshots during flow and at the final frame.
            if(f%10==0 || f==169) begin
                check_grid;
                if(total!=96) $fatal(1,"Grain loss: %0d",total);
            end
        end
        if(bottom!=96) $fatal(1,"Not all grains passed the neck: %0d",bottom);
        move_y=-1;
        for(f=170;f<340;f=f+1) begin
            model_frame;
            @(negedge clk);step_event=1;
            @(negedge clk);step_event=0;
            wait_idle;
            if(!frame_done) $fatal(1,"No upward frame completion");
            if(f%10==0 || f==339)begin
                check_grid;
                if(total!=96) $fatal(1,"Grain loss while going up");
            end
        end
        if(bottom!=0) $fatal(1,"Grains did not return through neck: %0d",bottom);
        $display("PASS: exact 36x128 outline, wall rejection, 96 grains through neck DOWN and UP without loss");
        $finish;
    end
    initial begin #200000000; $fatal(1,"Watchdog timeout"); end
endmodule
