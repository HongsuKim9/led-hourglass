`timescale 1ns / 1ps

// A complete seeded, timed sand subsystem. Not a board/LCD/IMU/flip-FSM top.
// One 30 Hz slot: calculate quotas -> arrivals/departures -> gravity frame.
// clear cancels and rebuilds ALL cells, including any in-flight reservations.
// start_event is accepted only when start_ready. New sessions require clear.
module hourglass_timed_scene #(
    parameter integer WIDTH=36,HEIGHT=128,GRAINS=1400,
    parameter integer CYCLES_PER_UPDATE=400_000,UPDATES_PER_SECOND=30,
    parameter integer LEAD_UPDATES=5,
    parameter integer ADDR_WIDTH=$clog2(WIDTH*HEIGHT),
    parameter integer COUNT_WIDTH=(GRAINS>0)?$clog2(GRAINS+1):1,
    parameter integer UPDATE_WIDTH=$clog2(65535*UPDATES_PER_SECOND+1),
    parameter integer ENABLE_DISPLAY_HOLD=0
)(
    input wire clk,rst,clear,start_event,pause_req,
    input wire [15:0] set_seconds,
    input wire signed [9:0] gx,gy,
    input wire read_en,
    input wire [ADDR_WIDTH-1:0] read_addr,
    output wire read_ready,read_data,read_wall,
    output reg read_valid,
    output wire busy,loading,start_ready,start_accepted,
    output reg active,time_done,done,fault,deadline_miss,
    output reg [15:0] remaining_seconds,
    output reg [UPDATE_WIDTH-1:0] elapsed_updates,
    output wire [COUNT_WIDTH-1:0] target_grains,departure_target,in_flight,
    output reg [COUNT_WIDTH-1:0] launched_grains,delivered_grains,corrected_grains,
    output reg launch_event,arrival_event,event_outlet,event_corrected,
    output wire frame_start,frame_done,
    input wire display_hold,
    output reg [COUNT_WIDTH-1:0] flight_left,flight_right
);
    localparam integer DEPTH=(GRAINS*LEAD_UPDATES+UPDATES_PER_SECOND-1)/UPDATES_PER_SECOND+2;
    localparam integer PTR_WIDTH=(DEPTH>1)?$clog2(DEPTH):1;
    localparam QUIET=0,QUOTAS=1,JOB_WAIT=2,GRAVITY_WAIT=3,FRAME_WAIT=4;
    reg [2:0] state;
    reg session_started,frame_pending,job_arrival;
    reg [$clog2(UPDATES_PER_SECOND+1)-1:0] subsecond;
    reg [PTR_WIDTH-1:0] head,tail;
    reg [1:0] flight_queue[0:DEPTH-1]; // {already corrected, outlet right}
    wire scene_rst=rst||clear;
    wire hold_display=ENABLE_DISPLAY_HOLD&&display_hold;
    wire frame_tick,time_tick,seed_done,grid_busy;
    wire [ADDR_WIDTH:0] grains_loaded;
    wire seed_edit_en,seed_edit_data;
    wire [ADDR_WIDTH-1:0] seed_edit_addr;
    wire arrival_budget_busy,departure_budget_busy,arrival_budget_done;
    wire quotas_ready=!arrival_budget_busy&&!departure_budget_busy;
    wire command_ready,job_done,job_failed,job_corrected,job_outlet;
    wire job_read_en,job_edit_en,job_edit_data;
    wire [ADDR_WIDTH-1:0] job_read_addr,job_edit_addr;
    wire choose_arrival=(delivered_grains<target_grains)&&(in_flight!=0);
    wire choose_launch=!choose_arrival&&(launched_grains<departure_target)&&(in_flight<DEPTH);
    wire command_valid=(state==QUOTAS)&&quotas_ready&&(choose_arrival||choose_launch)&&!loading;
    wire gravity_request=(state==QUOTAS)&&quotas_ready&&!choose_arrival&&!choose_launch&&frame_pending;
    wire move_valid;
    wire signed [1:0] move_x,move_y;
    wire grid_read_en=job_read_en||(read_en&&read_ready);
    wire [ADDR_WIDTH-1:0] grid_read_addr=job_read_en?job_read_addr:read_addr;
    wire settings_ok=(set_seconds!=0)&&(set_seconds*UPDATES_PER_SECOND>=GRAINS);

    assign in_flight=launched_grains-delivered_grains;
    assign busy=loading||grid_busy||(state!=QUIET);
    assign start_ready=!scene_rst&&!busy&&!session_started&&!read_en&&!hold_display;
    assign start_accepted=start_event&&start_ready&&settings_ok;
    assign read_ready=!scene_rst&&!busy&&!frame_tick&&!start_event;
    assign time_tick=frame_tick&&active&&!pause_req;
    assign frame_start=(state==GRAVITY_WAIT)&&move_valid&&!grid_busy&&!scene_rst;

    second_tick #(.CYCLES_PER_TICK(CYCLES_PER_UPDATE)) quantum_clock (
        .clk(clk),.rst(scene_rst),.clear(loading||start_accepted),.enable(1'b1),.tick_1s(frame_tick));
    sand_budget #(.TOTAL_GRAINS(GRAINS),.UPDATES_PER_SECOND(UPDATES_PER_SECOND),
        .COUNT_WIDTH(COUNT_WIDTH)) arrivals (
        .clk(clk),.rst(scene_rst),.clear(1'b0),.start_event(start_accepted),
        .enable(1'b1),.update_tick(time_tick),.set_seconds(set_seconds),
        .target_grains(target_grains),.busy(arrival_budget_busy),.done(arrival_budget_done));
    sand_budget #(.TOTAL_GRAINS(GRAINS),.UPDATES_PER_SECOND(UPDATES_PER_SECOND),
        .COUNT_WIDTH(COUNT_WIDTH),.LOOKAHEAD_UPDATES(LEAD_UPDATES)) departures (
        .clk(clk),.rst(scene_rst),.clear(1'b0),.start_event(start_accepted),
        .enable(1'b1),.update_tick(time_tick),.set_seconds(set_seconds),
        .target_grains(departure_target),.busy(departure_budget_busy),.done());

    sand_seed #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.GRAINS(GRAINS),.ADDR_WIDTH(ADDR_WIDTH)) seed (
        .clk(clk),.rst(scene_rst),.grid_busy(grid_busy),.edit_en(seed_edit_en),
        .edit_addr(seed_edit_addr),.edit_data(seed_edit_data),.loading(loading),
        .seed_done(seed_done),.grains_loaded(grains_loaded));
    gravity_step gravity (
        .clk(clk),.rst(scene_rst),.update_event(gravity_request),.gx(gx),.gy(gy),
        .move_x(move_x),.move_y(move_y),.move_valid(move_valid));
    sand_transfer #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.ADDR_WIDTH(ADDR_WIDTH)) transfer (
        .clk(clk),.rst(scene_rst),.command_valid(command_valid),
        .command_arrival(choose_arrival),.command_outlet(flight_queue[head][0]),
        .gx(gx),.gy(gy),.command_ready(command_ready),.done(job_done),.failed(job_failed),
        .corrected(job_corrected),.outlet(job_outlet),
        .read_en(job_read_en),.read_addr(job_read_addr),.read_data(read_data),.read_wall(read_wall),
        .edit_en(job_edit_en),.edit_addr(job_edit_addr),.edit_data(job_edit_data));
    sand_grid_bram #(.WIDTH(WIDTH),.HEIGHT(HEIGHT),.VESSEL_WALLS(1),
        .ADDR_WIDTH(ADDR_WIDTH),.CONTROLLED_TRANSFER(1)) grid (
        .clk(clk),.rst(scene_rst),.step_event(frame_start),.move_x(move_x),.move_y(move_y),
        .edit_en(seed_edit_en||job_edit_en),
        .edit_addr(loading?seed_edit_addr:job_edit_addr),.edit_data(loading?seed_edit_data:job_edit_data),
        .read_en(grid_read_en),.read_addr(grid_read_addr),.read_data(read_data),.read_wall(read_wall),
        .busy(grid_busy),.frame_done(frame_done),.allow_down(1'b0),.allow_up(1'b0),
        .crossing_down(),.crossing_up());

    always @(posedge clk) begin
        if(scene_rst) begin
            state<=QUIET;session_started<=0;frame_pending<=0;job_arrival<=0;
            active<=0;time_done<=0;done<=0;fault<=0;deadline_miss<=0;
            remaining_seconds<=0;elapsed_updates<=0;subsecond<=0;
            launched_grains<=0;delivered_grains<=0;corrected_grains<=0;head<=0;tail<=0;
            flight_left<=0;flight_right<=0;
            launch_event<=0;arrival_event<=0;event_outlet<=0;event_corrected<=0;read_valid<=0;
        end else begin
            launch_event<=0;arrival_event<=0;
            read_valid<=read_en&&read_ready;
            if(seed_done&&grains_loaded!=GRAINS)fault<=1;
            if(start_event&&start_ready&&!settings_ok)fault<=1;
            if(frame_tick&&!loading)begin
                frame_pending<=1;
                if(state!=QUIET||hold_display)deadline_miss<=1;
            end
            if(time_tick)begin
                elapsed_updates<=elapsed_updates+1'b1;
                if(subsecond==UPDATES_PER_SECOND-1)begin
                    subsecond<=0;remaining_seconds<=remaining_seconds-1'b1;
                    if(remaining_seconds==1)begin active<=0;time_done<=1;end
                end else subsecond<=subsecond+1'b1;
            end
            if(time_done&&arrival_budget_done&&delivered_grains==GRAINS&&in_flight==0)done<=1;

            if(start_accepted)begin
                session_started<=1;active<=1;remaining_seconds<=set_seconds;
                elapsed_updates<=0;subsecond<=0;time_done<=0;done<=0;
                frame_pending<=0;state<=QUOTAS;
            end else if(!loading)case(state)
                QUIET:if((frame_tick||frame_pending)&&!hold_display)state<=QUOTAS;
                QUOTAS:if(quotas_ready)begin
                    if(command_valid&&command_ready)begin job_arrival<=choose_arrival;state<=JOB_WAIT;end
                    else if(gravity_request)begin frame_pending<=0;state<=GRAVITY_WAIT;end
                    else if(!choose_arrival&&!choose_launch)begin
                        if(delivered_grains<target_grains)fault<=1;
                        state<=QUIET;
                    end
                end
                JOB_WAIT:if(job_done)begin
                    if(job_failed)begin fault<=1;state<=QUIET;end
                    else begin
                        event_outlet<=job_outlet;event_corrected<=job_corrected;
                        if(job_arrival)begin
                            delivered_grains<=delivered_grains+1'b1;arrival_event<=1;
                            if(flight_queue[head][0])flight_right<=flight_right-1'b1;
                            else flight_left<=flight_left-1'b1;
                            if(job_corrected&&!flight_queue[head][1])corrected_grains<=corrected_grains+1'b1;
                            if(head==DEPTH-1)head<=0;else head<=head+1'b1;
                        end else begin
                            launched_grains<=launched_grains+1'b1;launch_event<=1;
                            if(job_outlet)flight_right<=flight_right+1'b1;
                            else flight_left<=flight_left+1'b1;
                            flight_queue[tail]<={job_corrected,job_outlet};
                            if(job_corrected)corrected_grains<=corrected_grains+1'b1;
                            if(tail==DEPTH-1)tail<=0;else tail<=tail+1'b1;
                        end
                        state<=QUOTAS;
                    end
                end
                GRAVITY_WAIT:if(move_valid)state<=FRAME_WAIT;
                FRAME_WAIT:if(frame_done)state<=QUIET;
                default:state<=QUIET;
            endcase
        end
    end
endmodule
