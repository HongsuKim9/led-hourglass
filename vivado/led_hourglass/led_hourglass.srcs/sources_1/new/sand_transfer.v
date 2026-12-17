`timescale 1ns / 1ps

// One serialized BRAM transaction: remove one source grain OR place one arrival.
// The caller owns the idle grid throughout a command; it must not animate/edit.
// read_data/read_wall are synchronous, valid one cycle after read_en.
module sand_transfer #(
    parameter integer WIDTH=36,HEIGHT=128,
    parameter integer ADDR_WIDTH=$clog2(WIDTH*HEIGHT)
)(
    input wire clk,rst,command_valid,command_arrival,command_outlet,
    input wire signed [9:0] gx,gy,
    output wire command_ready,
    output reg done,failed,corrected,outlet,
    output wire read_en,
    output wire [ADDR_WIDTH-1:0] read_addr,
    input wire read_data,read_wall,
    output wire edit_en,edit_data,
    output wire [ADDR_WIDTH-1:0] edit_addr
);
    localparam integer MID=HEIGHT/2,LEFT=WIDTH/2-1,RIGHT=WIDTH/2;
    localparam IDLE=0,SCAN_REQ=1,SCAN_CHECK=2,EXIT_REQ=3,EXIT_CHECK=4,
        CHOOSE=5,WRITE=6,FAIL=7;
    reg [2:0] state;
    reg arrival,requested_outlet,last_outlet;
    reg signed [9:0] gravity_x,gravity_y;
    reg [ADDR_WIDTH-1:0] scan_addr,best_addr,chosen_addr;
    reg [$clog2(WIDTH)-1:0] scan_x;
    reg [$clog2(HEIGHT)-1:0] scan_y;
    reg [31:0] best_distance;
    reg found,exit_index;
    reg [1:0] source_present,exit_empty;
    wire preferred=!last_outlet;
    integer delta_x,delta_y;
    reg [31:0] distance_squared;
    integer s,d,score,best_score;
    reg natural_found,natural_outlet;
    reg [ADDR_WIDTH-1:0] natural_addr;
    wire [ADDR_WIDTH-1:0] exit_addr=MID*WIDTH+LEFT+exit_index;

    assign command_ready=(state==IDLE)&&!rst;
    assign read_en=!rst&&((state==SCAN_REQ)||(state==EXIT_REQ));
    assign read_addr=(state==EXIT_REQ)?exit_addr:scan_addr;
    assign edit_en=!rst&&(state==WRITE);
    assign edit_data=arrival;
    assign edit_addr=chosen_addr;

    always @(*) begin
        if(arrival) begin
            delta_x=$signed({1'b0,scan_x})-(LEFT+requested_outlet);
            delta_y=$signed({1'b0,scan_y})-MID;
        end else begin
            // Twice the coordinate keeps the center between the two neck cells.
            delta_x=2*$signed({1'b0,scan_x})-(WIDTH-1);
            delta_y=2*($signed({1'b0,scan_y})-(MID-1));
        end
        distance_squared=delta_x*delta_x+delta_y*delta_y;
        natural_found=0;natural_outlet=preferred;natural_addr=0;best_score=0;score=0;
        for(s=0;s<2;s=s+1)for(d=0;d<2;d=d+1) begin
            // Normalize diagonal projection by 1/sqrt(2), in integer arithmetic.
            if(s==d)score=$signed(gravity_y)*256;
            else if(d>s)score=($signed(gravity_y)+$signed(gravity_x))*181;
            else score=($signed(gravity_y)-$signed(gravity_x))*181;
            if(source_present[s]&&exit_empty[d]&&score>0 &&
               (!natural_found || score>best_score ||
                (score==best_score && d==preferred && natural_outlet!=preferred))) begin
                natural_found=1;natural_outlet=d;natural_addr=(MID-1)*WIDTH+LEFT+s;
                best_score=score;
            end
        end
    end

    always @(posedge clk) begin
        if(rst) begin
            state<=IDLE;done<=0;failed<=0;corrected<=0;outlet<=0;
            arrival<=0;requested_outlet<=0;last_outlet<=1;
            gravity_x<=0;gravity_y<=0;scan_addr<=0;scan_x<=0;scan_y<=0;
            best_addr<=0;chosen_addr<=0;best_distance<=32'hffffffff;
            found<=0;exit_index<=0;source_present<=0;exit_empty<=0;
        end else begin
            done<=0;failed<=0;
            case(state)
                IDLE:if(command_valid) begin
                    arrival<=command_arrival;requested_outlet<=command_outlet;
                    gravity_x<=gx;gravity_y<=gy;
                    scan_x<=0;scan_y<=command_arrival?MID:0;
                    scan_addr<=command_arrival?MID*WIDTH:0;
                    found<=0;source_present<=0;exit_empty<=0;
                    best_distance<=32'hffffffff;state<=SCAN_REQ;
                end
                SCAN_REQ:state<=SCAN_CHECK;
                SCAN_CHECK:begin
                    if(!read_wall && (arrival?!read_data:read_data)) begin
                        if(!found || distance_squared<best_distance ||
                           (!arrival && distance_squared==best_distance && scan_x==LEFT+preferred)) begin
                            found<=1;best_addr<=scan_addr;best_distance<=distance_squared;
                        end
                    end
                    if(!arrival && scan_y==MID-1) begin
                        if(scan_x==LEFT)source_present[0]<=read_data&&!read_wall;
                        if(scan_x==RIGHT)source_present[1]<=read_data&&!read_wall;
                    end
                    if((arrival && !read_wall && !read_data && distance_squared==0) ||
                       scan_addr==(arrival?WIDTH*HEIGHT-1:MID*WIDTH-1)) begin
                        if(arrival)state<=CHOOSE;
                        else begin exit_index<=0;state<=EXIT_REQ;end
                    end else begin
                        scan_addr<=scan_addr+1'b1;
                        if(scan_x==WIDTH-1)begin scan_x<=0;scan_y<=scan_y+1'b1;end
                        else scan_x<=scan_x+1'b1;
                        state<=SCAN_REQ;
                    end
                end
                EXIT_REQ:state<=EXIT_CHECK;
                EXIT_CHECK:begin
                    exit_empty[exit_index]<=!read_data&&!read_wall;
                    if(exit_index)state<=CHOOSE;
                    else begin exit_index<=1;state<=EXIT_REQ;end
                end
                CHOOSE:begin
                    if(!found)state<=FAIL;
                    else begin
                        chosen_addr<=(!arrival&&natural_found)?natural_addr:best_addr;
                        if(arrival)begin
                            outlet<=requested_outlet;
                            corrected<=(best_addr/ WIDTH)!=MID;
                        end else if(natural_found)begin outlet<=natural_outlet;corrected<=0;end
                        else begin
                            // Relative tilt threshold, independent of IMU scaling.
                            if($signed(gravity_x)*20 > ($signed(gravity_y)<0?-$signed(gravity_y):$signed(gravity_y))*3)
                                outlet<=1;
                            else if(-$signed(gravity_x)*20 > ($signed(gravity_y)<0?-$signed(gravity_y):$signed(gravity_y))*3)
                                outlet<=0;
                            else outlet<=preferred;
                            corrected<=1;
                        end
                        state<=WRITE;
                    end
                end
                WRITE:begin
                    if(!arrival)last_outlet<=outlet;
                    done<=1;state<=IDLE;
                end
                FAIL:begin failed<=1;done<=1;state<=IDLE;end
                default:state<=IDLE;
            endcase
        end
    end
endmodule
