`timescale 1ns / 1ps
module tb_sand_transfer;
    localparam W=36,H=128,N=W*H,A=$clog2(N);
    reg clk=0;always #5 clk=~clk;
    reg rst=1,valid=0,arrival=0,requested_outlet=0;
    reg signed [9:0] gx=0,gy=256;
    wire ready,done,failed,corrected,outlet,read_en,edit_en,edit_data,shape_wall;
    wire [A-1:0] read_addr,edit_addr;
    reg read_data=0,read_wall=0;
    reg memory[0:N-1];
    integer n,i,left_count,right_count,last_write,writes=0;
    hourglass_mask shape(.cell_addr(read_addr),.is_wall(shape_wall));
    sand_transfer dut(.clk(clk),.rst(rst),.command_valid(valid),.command_arrival(arrival),
        .command_outlet(requested_outlet),.gx(gx),.gy(gy),.command_ready(ready),
        .done(done),.failed(failed),.corrected(corrected),.outlet(outlet),
        .read_en(read_en),.read_addr(read_addr),.read_data(read_data),.read_wall(read_wall),
        .edit_en(edit_en),.edit_addr(edit_addr),.edit_data(edit_data));
    always @(posedge clk)begin
        if(read_en)begin read_data<=memory[read_addr];read_wall<=shape_wall;end
        if(edit_en)begin memory[edit_addr]<=edit_data;last_write=edit_addr;writes=writes+1;end
    end
    task command;
        integer cycles;
        begin
            while(!ready)begin @(posedge clk);#1;end
            @(negedge clk);valid=1;
            @(negedge clk);valid=0;cycles=0;
            while(!done)begin @(posedge clk);#1;cycles=cycles+1;if(cycles>N*3)$fatal(1,"command timeout");end
        end
    endtask
    initial begin
        for(i=0;i<N;i=i+1)memory[i]=0;
        memory[63*W+17]=1;memory[63*W+18]=1;
        repeat(2)@(posedge clk);
        @(negedge clk);rst=0;
        left_count=0;right_count=0;
        for(n=0;n<100;n=n+1)begin
            command;
            if(failed||corrected)$fatal(1,"natural upright crossing");
            if(outlet)right_count=right_count+1;else left_count=left_count+1;
            @(negedge clk);memory[last_write]=1;
        end
        if(left_count!=50||right_count!=50)$fatal(1,"outlet bias %0d/%0d",left_count,right_count);
        gx=147;gy=210;command;
        if(failed||corrected||!outlet)$fatal(1,"right-leaning natural outlet");
        @(negedge clk);memory[last_write]=1;gx=-147;
        command;
        if(failed||corrected||outlet)$fatal(1,"left-leaning natural outlet");
        @(negedge clk);memory[63*W+17]=0;memory[63*W+18]=0;memory[0]=1;gx=0;gy=256;
        command;
        if(failed||!corrected||last_write!=0)$fatal(1,"missing-neck source compensation");
        @(negedge clk);arrival=1;requested_outlet=0;memory[64*W+17]=1;memory[64*W+18]=1;
        command;
        if(failed||!corrected||last_write!=65*W+17)$fatal(1,"blocked-outlet compensation");
        @(negedge clk);arrival=0;i=writes;
        command;
        if(!failed||writes!=i)$fatal(1,"empty-source error must not write");
        $display("PASS tb_sand_transfer: 50/50 exits, signed tilt, source compensation, blocked outlet, empty-source protection");$finish;
    end
endmodule
