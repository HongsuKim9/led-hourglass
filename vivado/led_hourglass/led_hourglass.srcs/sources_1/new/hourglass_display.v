`timescale 1ns / 1ps
// Two-bank coherent sand snapshot -> 180x640 RGB565 ready/valid pixel stream.
// This is panel-independent; no guessed AXS15231B initialization or pinout.
module hourglass_display #(
    parameter integer COUNT_WIDTH=11,SHOW_TIME=1,RASTER_MODE=0
)(
    input wire clk,rst,invalidate,update_event,scene_busy,scene_loading,
    output wire display_hold,scene_read_en,
    output wire [12:0] scene_read_addr,
    input wire scene_read_ready,scene_read_valid,scene_read_data,
    input wire mirror,
    input wire [COUNT_WIDTH-1:0] flight_left,flight_right,
    input wire [20:0] elapsed_updates,
    input wire [15:0] display_seconds,
    output reg pixel_valid,
    input wire pixel_ready,
    output reg [15:0] pixel_rgb565,
    output reg pixel_first,pixel_last,
    output reg [7:0] pixel_x,
    output reg [9:0] pixel_y,
    output wire snapshot_ready,
    input wire raster_active,raster_frame_start,
    input wire [7:0] raster_x,
    input wire [9:0] raster_y
);
    localparam N=4608,C_IDLE=0,C_WAIT=1,C_REQ=2,C_DATA=3;
    localparam R_IDLE=0,R_REQ=1,R_DATA=2,R_SEND=3;
    (* ram_style="block" *) reg image[0:2*N-1];
    reg [1:0] capture_state,render_state;
    reg pending,back_ready,front_bank,capture_bank,front_valid;
    reg [12:0] capture_addr;
    reg back_mirror,front_mirror;
    reg [COUNT_WIDTH-1:0] back_left,back_right,front_left,front_right;
    reg [2:0] back_phase,front_phase;
    reg [15:0] back_seconds,front_seconds;
    wire take_frame=(RASTER_MODE?raster_frame_start:(render_state==R_IDLE))&&back_ready&&!invalidate;
    wire [7:0] requested_x=RASTER_MODE?raster_x:pixel_x;
    wire [9:0] requested_y=RASTER_MODE?raster_y:pixel_y;
    wire [7:0] logical_x=front_mirror?179-requested_x:requested_x;
    wire [9:0] logical_y=front_mirror?639-requested_y:requested_y;
    wire [12:0] cell_addr=(logical_y/5)*36+(logical_x/5);
    wire is_wall;
    reg image_bit,wall_bit,flight_bit,text_area,text_bit;
    integer lane,k,phase_row,tx,ty,digit_index,column,row;
    reg flight_now,text_now,text_region;
    reg [3:0] digit;
    reg [14:0] glyph;
    assign display_hold=(capture_state!=C_IDLE);
    assign scene_read_en=(capture_state==C_REQ)&&!invalidate;
    assign scene_read_addr=capture_addr;
    assign snapshot_ready=back_ready;
    hourglass_mask mask(.cell_addr(cell_addr),.is_wall(is_wall));
    function [14:0] font;
        input [3:0] d;
        begin
            case(d)
                0:font=15'b111101101101111;1:font=15'b010110010010111;
                2:font=15'b111001111100111;3:font=15'b111001111001111;
                4:font=15'b101101111001001;5:font=15'b111100111001111;
                6:font=15'b111100111101111;7:font=15'b111001010010010;
                8:font=15'b111101111101111;9:font=15'b111101111001111;
                default:font=15'b000010000010000;
            endcase
        end
    endfunction
    always @(*)begin
        flight_now=0;phase_row=0;lane=0;
        for(k=0;k<5;k=k+1)begin
            phase_row=62+(front_phase+k)%5;
            if(logical_y/5==phase_row)begin
                if(logical_x/5==17&&k<front_left)flight_now=1;
                if(logical_x/5==18&&k<front_right)flight_now=1;
            end
        end
        text_region=SHOW_TIME&&(logical_x>=60)&&(logical_x<120)&&(logical_y>=8)&&(logical_y<23);
        tx=logical_x-60;ty=logical_y-8;digit_index=tx/12;column=(tx/3)%4;row=ty/3;
        case(digit_index)
            0:digit=(front_seconds/600)%10;
            1:digit=(front_seconds/60)%10;
            2:digit=10;
            3:digit=(front_seconds%60)/10;
            default:digit=front_seconds%10;
        endcase
        glyph=font(digit);
        text_now=0;
        if(text_region&&column<3&&row<5)text_now=glyph[14-(row*3+column)];
    end
    always @(posedge clk)begin
        if(rst)begin
            capture_state<=C_IDLE;pending<=1;back_ready<=0;front_bank<=0;capture_bank<=1;capture_addr<=0;front_valid<=0;
            back_mirror<=0;front_mirror<=0;back_left<=0;back_right<=0;front_left<=0;front_right<=0;
            back_phase<=0;front_phase<=0;back_seconds<=0;front_seconds<=0;
        end else begin
            if(invalidate)begin capture_state<=C_IDLE;back_ready<=0;pending<=1;end
            else begin
                if(take_frame)begin
                    front_bank<=!front_bank;back_ready<=0;front_valid<=1;
                    front_mirror<=back_mirror;front_left<=back_left;front_right<=back_right;
                    front_phase<=back_phase;front_seconds<=back_seconds;
                end
                case(capture_state)
                    // Capture only immediately after a scene update (or boot),
                    // never at an arbitrary LCD-backpressure release time.
                    C_IDLE:if((pending||update_event)&&!back_ready&&!take_frame&&!scene_loading)begin
                        capture_bank<=!front_bank;capture_state<=C_WAIT;pending<=0;
                    end
                    C_WAIT:if(!scene_busy&&!scene_loading)begin
                        capture_addr<=0;back_mirror<=mirror;back_left<=flight_left;back_right<=flight_right;
                        back_phase<=elapsed_updates%5;back_seconds<=display_seconds;capture_state<=C_REQ;
                    end
                    C_REQ:if(scene_read_ready)capture_state<=C_DATA;
                    C_DATA:if(scene_read_valid)begin
                        image[(capture_bank?N:0)+capture_addr]<=scene_read_data;
                        if(capture_addr==N-1)begin back_ready<=1;capture_state<=C_IDLE;end
                        else begin capture_addr<=capture_addr+1'b1;capture_state<=C_REQ;end
                    end
                    default:capture_state<=C_IDLE;
                endcase
            end
        end
    end
    generate if(!RASTER_MODE)begin:stream
    always @(posedge clk)begin
        if(rst)begin
            render_state<=R_IDLE;pixel_valid<=0;pixel_first<=0;pixel_last<=0;
            pixel_rgb565<=0;pixel_x<=0;pixel_y<=0;
            image_bit<=0;wall_bit<=0;flight_bit<=0;text_area<=0;text_bit<=0;
        end else case(render_state)
            R_IDLE:if(take_frame)begin pixel_x<=0;pixel_y<=0;render_state<=R_REQ;end
            R_REQ:begin
                image_bit<=image[(front_bank?N:0)+cell_addr];wall_bit<=is_wall;
                flight_bit<=flight_now;text_area<=text_region;text_bit<=text_now;render_state<=R_DATA;
            end
            R_DATA:begin
                pixel_rgb565<=text_area?(text_bit?16'hffff:16'h0000):
                    (image_bit||flight_bit)?16'hffff:wall_bit?16'h0841:16'h0000;
                pixel_first<=(pixel_x==0)&&(pixel_y==0);pixel_last<=(pixel_x==179)&&(pixel_y==639);
                pixel_valid<=1;render_state<=R_SEND;
            end
            R_SEND:if(pixel_ready)begin
                pixel_valid<=0;
                if(pixel_last)render_state<=R_IDLE;
                else begin
                    if(pixel_x==179)begin pixel_x<=0;pixel_y<=pixel_y+1'b1;end
                    else pixel_x<=pixel_x+1'b1;
                    render_state<=R_REQ;
                end
            end
            default:render_state<=R_IDLE;
        endcase
    end
    end else begin:raster
        reg valid_delay,first_delay,last_delay;
        reg [7:0] x_delay;
        reg [9:0] y_delay;
        always @(posedge clk)begin
            if(rst)begin
                render_state<=R_IDLE;pixel_valid<=0;pixel_rgb565<=0;pixel_first<=0;pixel_last<=0;
                pixel_x<=0;pixel_y<=0;valid_delay<=0;first_delay<=0;last_delay<=0;
                x_delay<=0;y_delay<=0;image_bit<=0;wall_bit<=0;flight_bit<=0;text_area<=0;text_bit<=0;
            end else begin
                valid_delay<=raster_active;
                first_delay<=(raster_x==0)&&(raster_y==0);last_delay<=(raster_x==179)&&(raster_y==639);
                x_delay<=raster_x;y_delay<=raster_y;
                if(raster_active&&front_valid)begin
                    image_bit<=image[(front_bank?N:0)+cell_addr];wall_bit<=is_wall;
                    flight_bit<=flight_now;text_area<=text_region;text_bit<=text_now;
                end else begin image_bit<=0;wall_bit<=0;flight_bit<=0;text_area<=0;text_bit<=0;end
                pixel_valid<=valid_delay;pixel_first<=first_delay;pixel_last<=last_delay;
                pixel_x<=x_delay;pixel_y<=y_delay;
                pixel_rgb565<=text_area?(text_bit?16'hffff:16'h0000):
                    (image_bit||flight_bit)?16'hffff:wall_bit?16'h0841:16'h0000;
            end
        end
    end endgenerate
endmodule
