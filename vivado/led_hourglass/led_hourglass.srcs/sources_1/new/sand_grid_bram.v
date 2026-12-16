`timescale 1ns / 1ps

// move_x/y (-1,0,1) are sampled only when step_event starts a frame.
// Scan opposite motion so each destination has already been visited.
// External edits/reads require !busy. Reset clears one memory cell per clock.
module sand_grid_bram #(
    parameter integer WIDTH=36, HEIGHT=128, VESSEL_WALLS=0,
    parameter integer ADDR_WIDTH=(WIDTH*HEIGHT>1)?$clog2(WIDTH*HEIGHT):1,
    parameter integer CONTROLLED_TRANSFER=0
)(
    input wire clk,rst,step_event,
    input wire signed [1:0] move_x,move_y,
    input wire edit_en,
    input wire [ADDR_WIDTH-1:0] edit_addr,
    input wire edit_data,read_en,
    input wire [ADDR_WIDTH-1:0] read_addr,
    output wire read_data,
    output reg read_wall,
    output wire busy,
    output reg frame_done,
    // Used only when CONTROLLED_TRANSFER=1. Other movement is unaffected.
    input wire allow_down,allow_up,
    // Commit strobes: sample at posedge clk when the destination is written.
    output wire crossing_down,crossing_up
);
    localparam integer CELL_COUNT=WIDTH*HEIGHT;
    localparam integer NECK_BOUNDARY=(HEIGHT/2)*WIDTH;
    localparam integer X_BITS=(WIDTH>1)?$clog2(WIDTH):1;
    localparam integer Y_BITS=(HEIGHT>1)?$clog2(HEIGHT):1;
    localparam [3:0] CLEAR=0,IDLE=1,CELL_REQ=2,CELL_WAIT=3,
        SELECT_TARGET=4,TARGET_REQ=5,TARGET_WAIT=6,ERASE=7,PLACE=8,NEXT_CELL=9;
    reg [3:0] state;
    reg [ADDR_WIDTH-1:0] cursor,destination,clear_addr;
    reg [X_BITS-1:0] column,next_column;
    reg [Y_BITS-1:0] row,next_row;
    reg signed [1:0] frame_x,frame_y;
    reg scan_x_reverse,scan_y_reverse,column_major,prefer_right;  
    reg [1:0] candidate_index;
    integer offset_x,offset_y,target_x,target_y;
    reg target_inside;
    wire [X_BITS-1:0] start_x=scan_x_reverse?WIDTH-1:0;
    wire [X_BITS-1:0] end_x=scan_x_reverse?0:WIDTH-1;
    wire [Y_BITS-1:0] start_y=scan_y_reverse?HEIGHT-1:0;
    wire [Y_BITS-1:0] end_y=scan_y_reverse?0:HEIGHT-1;
    reg ram_write_en,ram_write_data,ram_read_en;
    reg [ADDR_WIDTH-1:0] ram_write_addr,ram_read_addr;
    wire write_is_wall,read_is_wall;
    assign busy=rst||(state!=IDLE);
    wire destination_down=(cursor<NECK_BOUNDARY)&&(destination>=NECK_BOUNDARY);
    wire destination_up=(cursor>=NECK_BOUNDARY)&&(destination<NECK_BOUNDARY);
    wire transfer_allowed=!CONTROLLED_TRANSFER ||
        ((!destination_down||allow_down)&&(!destination_up||allow_up));
    assign crossing_down=!rst&&(state==PLACE)&&destination_down;
    assign crossing_up=!rst&&(state==PLACE)&&destination_up;

    generate
        if(VESSEL_WALLS) begin:vessel
            hourglass_mask #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.ADDR_WIDTH(ADDR_WIDTH)) write_mask (
                .cell_addr(ram_write_addr),.is_wall(write_is_wall));
            hourglass_mask #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.ADDR_WIDTH(ADDR_WIDTH)) read_mask (
                .cell_addr(ram_read_addr),.is_wall(read_is_wall));
        end else begin:rectangle
            assign write_is_wall=0;
            assign read_is_wall=0;
        end
    endgenerate
    always @(posedge clk) begin
        if(rst) read_wall<=0;
        else if(ram_read_en) read_wall<=read_is_wall;
    end
    sand_bram #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.ADDR_WIDTH(ADDR_WIDTH)) memory (
        .clk(clk),.write_en(ram_write_en&&(!ram_write_data||!write_is_wall)),
        .write_addr(ram_write_addr),.write_data(ram_write_data),
        .read_en(ram_read_en),.read_addr(ram_read_addr),.read_data(read_data)
    );

    // Primary offset, then two alternatives; alternate tied choices per frame.
    always @(*) begin
        offset_x=frame_x;offset_y=frame_y;
        if(candidate_index!=0) begin
            if(frame_x==0) begin
                if((candidate_index==1)==prefer_right) offset_x=1;
                else offset_x=-1;
            end else if(frame_y==0) begin
                if((candidate_index==1)==prefer_right) offset_y=1;
                else offset_y=-1;
            end else begin
                if((candidate_index==1)==prefer_right) offset_y=0;
                else offset_x=0;
            end
        end
        target_x=column;target_x=target_x+offset_x;
        target_y=row;target_y=target_y+offset_y;
        target_inside=(target_x>=0)&&(target_x<WIDTH)&&(target_y>=0)&&(target_y<HEIGHT);
    end

    // Horizontal motion requires column-major order: all candidate destinations
    // are in an already visited column, regardless of their row.
    always @(*) begin
        next_column=column;next_row=row;
        if(column_major) begin
            if(row==end_y) begin
                next_row=start_y;
                if(scan_x_reverse) next_column=column-1'b1;
                else next_column=column+1'b1;
            end else if(scan_y_reverse) next_row=row-1'b1;
            else next_row=row+1'b1;
        end else begin
            if(column==end_x) begin
                next_column=start_x;
                if(scan_y_reverse) next_row=row-1'b1;
                else next_row=row+1'b1;
            end else if(scan_x_reverse) next_column=column-1'b1;
            else next_column=column+1'b1;
        end
    end

    always @(*) begin
        ram_write_en=0;ram_write_addr=0;ram_write_data=0;
        ram_read_en=0;ram_read_addr=0;
        if(!rst) begin
            case(state)
                CLEAR:begin ram_write_en=1;ram_write_addr=clear_addr;end
                IDLE:begin
                    ram_write_en=edit_en;ram_write_addr=edit_addr;ram_write_data=edit_data;
                    ram_read_en=read_en;ram_read_addr=read_addr;
                end
                CELL_REQ:begin ram_read_en=1;ram_read_addr=cursor;end
                TARGET_REQ:begin ram_read_en=1;ram_read_addr=destination;end
                // Authorize before erasing. Once erased, PLACE must complete,
                // even if pause arrives on the following clock.
                ERASE:begin ram_write_en=transfer_allowed;ram_write_addr=cursor;end
                PLACE:begin ram_write_en=1;ram_write_addr=destination;ram_write_data=1;end
                default:begin end
            endcase
        end
    end

    always @(posedge clk) begin
        if(rst) begin
            state<=CLEAR;clear_addr<=0;cursor<=0;destination<=0;column<=0;row<=0;
            frame_x<=0;frame_y<=0;scan_x_reverse<=1;scan_y_reverse<=1;
            column_major<=0;prefer_right<=0;candidate_index<=0;frame_done<=0;
        end else begin
            frame_done<=0;
            case(state)
                CLEAR:if(clear_addr==CELL_COUNT-1) state<=IDLE;
                    else clear_addr<=clear_addr+1'b1;
                IDLE:if(step_event&&!edit_en) begin
                    frame_x<=move_x;frame_y<=move_y;
                    scan_x_reverse<=(move_x>=0);scan_y_reverse<=(move_y>=0);
                    column_major<=(move_y==0)&&(move_x!=0);
                    if(move_x<0) column<=0;else column<=WIDTH-1;
                    if(move_y<0) row<=0;else row<=HEIGHT-1;
                    if(move_y<0) begin
                        if(move_x<0) cursor<=0;else cursor<=WIDTH-1;
                    end else begin
                        if(move_x<0) cursor<=(HEIGHT-1)*WIDTH;else cursor<=CELL_COUNT-1;
                    end
                    prefer_right<=!prefer_right;state<=CELL_REQ;
                end
                CELL_REQ:state<=CELL_WAIT;
                CELL_WAIT:begin
                    candidate_index<=0;
                    if(read_data&&!read_wall&&((frame_x!=0)||(frame_y!=0))) state<=SELECT_TARGET;
                    else state<=NEXT_CELL;
                end
                SELECT_TARGET:begin
                    if(target_inside) begin
                        destination<=target_y*WIDTH+target_x;state<=TARGET_REQ;
                    end else if(candidate_index==2) state<=NEXT_CELL;
                    else candidate_index<=candidate_index+1'b1;
                end
                TARGET_REQ:state<=TARGET_WAIT;
                TARGET_WAIT:begin
                    if(!read_data&&!read_wall) state<=ERASE;
                    else if(candidate_index==2) state<=NEXT_CELL;
                    else begin candidate_index<=candidate_index+1'b1;state<=SELECT_TARGET;end
                end
                ERASE:begin
                    if(transfer_allowed) state<=PLACE;
                    else if(candidate_index==2) state<=NEXT_CELL;
                    else begin candidate_index<=candidate_index+1'b1;state<=SELECT_TARGET;end
                end
                PLACE:state<=NEXT_CELL;
                NEXT_CELL:begin
                    if(column==end_x&&row==end_y) begin state<=IDLE;frame_done<=1;end
                    else begin
                        column<=next_column;row<=next_row;
                        cursor<=next_row*WIDTH+next_column;state<=CELL_REQ;
                    end
                end
                default:begin state<=CLEAR;clear_addr<=0;end
            endcase
        end
    end
endmodule
