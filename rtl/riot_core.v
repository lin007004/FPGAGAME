`timescale 1ns/1ps
module riot_core #(
    parameter TICKS_PER_SECOND = 72
)(
    input wire clk,
    input wire reset,
    input wire frame_tick,
    input wire [3:0] buttons,    // up, down, left, right
    input wire fire,
    input wire spread,
    output reg [1:0] mode,
    output reg [8:0] player_x, player_y,
    output reg [1:0] facing,
    output reg [2:0] hearts,
    output reg [3:0] seconds_tens, seconds_ones,
    output reg [3:0] score_tens, score_ones,
    output wire player_flash,
    output wire muzzle,
    output reg boss_active,
    output wire boss_warning,
    output wire [3:0] boss_health,
    output reg [3:0] mobs_active,
    output wire [35:0] mobs_x, mobs_y,
    output reg [3:0] mobs_fast,
    output wire [3:0] mobs_flash,
    output reg [11:0] shots_active,
    output wire [107:0] shots_x, shots_y,
    output reg [2:0] bolts_active,
    output wire [26:0] bolts_x, bolts_y
);
    localparam TITLE = 0, PLAY = 1, CLEAR = 2, LOST = 3;
    localparam WAIT_FRAME = 0, MOVE = 1, MOBS = 2, SPAWN = 3, SHOTS = 4,
               FIRE_PLAYER = 5, BOLTS = 6, FIRE_BOSS = 7, CONTACT = 8,
               SHOT_ADVANCE = 9, SHOT_COMPARE = 10, SHOT_APPLY = 11,
               MOB_READ = 12, MOB_MOVE = 13, BOLT_MOVE = 14, BOLT_APPLY = 15, FIRE_LANES = 16, CONTACT_READ = 17;
    localparam RIGHT = 0, LEFT = 1, DOWN = 2, UP = 3;
    localparam [8:0] MIN_X=18, MAX_X=381, MIN_Y=57, MAX_Y=281;
    localparam integer HIT_GRACE = TICKS_PER_SECOND * 3 / 4;
    localparam integer BOSS_PERIOD = 2 * TICKS_PER_SECOND;
    localparam integer WARNING_TICKS = TICKS_PER_SECOND / 2;
    reg [4:0] step;
    reg [3:0] slot;
    reg [7:0] tick_count;
    reg [7:0] spawn_wait, boss_wait, grace;
    reg [4:0] shot_wait;
    reg [1:0] next_group;
    reg [1:0] launch_index;
    reg [7:0] rng;
    reg [2:0] flash_time;
    reg fire_previous, fire_now, spread_now;
    reg [3:0] held;
    reg [8:0] enemy_x [0:3], enemy_y [0:3];
    reg [3:0] enemy_hp [0:3];
    reg [2:0] enemy_light [0:3];
    reg [8:0] shot_x [0:11], shot_y [0:11];
    reg [1:0] shot_dir [0:11];
    reg [5:0] shot_age [0:11];
    reg [8:0] bolt_x [0:2], bolt_y [0:2];
    reg [1:0] bolt_dir;
    reg [1:0] boss_aim;
    reg [8:0] work_x, work_y, next_x, next_y, delta_x, delta_y;
    reg [1:0] work_dir, target_slot;
    reg target_hit;
    reg [8:0] boss_aim_x, boss_aim_y;

    assign player_flash = grace != 0 && grace[2];
    assign muzzle = flash_time != 0;
    assign boss_health = boss_active ? enemy_hp[0] : 4'd0;
    assign boss_warning = boss_active && boss_wait <= WARNING_TICKS;
    genvar n;
    generate
        for (n=0; n<4; n=n+1) begin: gen_mobs
            assign mobs_x[n*9+:9] = enemy_x[n];
            assign mobs_y[n*9+:9] = enemy_y[n];
            assign mobs_flash[n] = enemy_light[n] != 0;
        end
        for (n=0; n<12; n=n+1) begin: gen_shots
            assign shots_x[n*9+:9] = shot_x[n];
            assign shots_y[n*9+:9] = shot_y[n];
        end
        for (n=0; n<3; n=n+1) begin: gen_bolts
            assign bolts_x[n*9+:9] = bolt_x[n];
            assign bolts_y[n*9+:9] = bolt_y[n];
        end
    endgenerate

    function [8:0] distance;
        input [8:0] a, b;
        begin distance = a >= b ? a-b : b-a; end
    endfunction

    function [8:0] advance;
        input [8:0] position, low, high, speed;
        input positive, negative;
        begin
            advance = position;
            if (positive && !negative)
                advance = position > high - speed ? high : position + speed;
            if (negative && !positive)
                advance = position < low + speed ? low : position-speed;
        end
    endfunction

    wire [1:0] mob_slot = slot[1:0];
    wire [8:0] mob_speed = boss_active && mob_slot == 0 ? 9'd1 :
                           mobs_fast[mob_slot] && !tick_count[0] ? 9'd2 :
                           !mobs_fast[mob_slot] && tick_count[1:0] == 0 ? 9'd0 : 9'd1;
    wire [1:0] toward_player = distance(enemy_x[0],player_x) >= distance(enemy_y[0],player_y) ?
                               (player_x < enemy_x[0] ? LEFT : RIGHT) :
                               (player_y < enemy_y[0] ? UP : DOWN);
    wire [3:0] group_base = {2'd0,next_group} + {1'b0,next_group,1'b0};
    wire [3:0] firing_slot = group_base + launch_index;
    wire [8:0] player_shot_x = advance(player_x,0,399,13,facing==RIGHT,facing==LEFT);
    wire [8:0] player_shot_y = advance(player_y,40,299,13,facing==DOWN,facing==UP);
    wire [8:0] lane_x = advance(next_x,0,399,9,
                                 facing[1] && launch_index==2, facing[1] && launch_index==0);
    wire [8:0] lane_y = advance(next_y,40,299,9,
                                 !facing[1] && launch_index==2, !facing[1] && launch_index==0);
    wire [8:0] shot_next_x = advance(work_x,0,399,7,work_dir==RIGHT,work_dir==LEFT);
    wire [8:0] shot_next_y = advance(work_y,40,299,7,work_dir==DOWN,work_dir==UP);
    wire [8:0] bolt_next_x = advance(work_x,0,399,3,bolt_dir==RIGHT,bolt_dir==LEFT);
    wire [8:0] bolt_next_y = advance(work_y,40,299,3,bolt_dir==DOWN,bolt_dir==UP);

    function near_axis;
        input [8:0] a, b, reach;
        reg [8:0] low_delta;
        begin
            low_delta = a - b + reach;
            near_axis = low_delta <= {reach[7:0],1'b0};
        end
    endfunction

    reg hit;
    reg [1:0] hit_slot;
    integer k;
    always @* begin
        hit = 0;
        hit_slot = 0;
        for (integer i=0; i<4; i=i+1) begin
            if (mobs_active[i] &&
                near_axis(next_x,enemy_x[i],boss_active && i==0 ? 9'd13 : 9'd8) &&
                near_axis(next_y,enemy_y[i],boss_active && i==0 ? 9'd13 : 9'd9)) begin
                hit = 1;
                hit_slot = i[1:0];
            end
        end
    end

    task add_point;
        begin
            if (score_ones != 9) score_ones <= score_ones + 1'b1;
            else if (score_tens != 9) begin
                score_tens <= score_tens + 1'b1;
                score_ones <= 0;
            end
        end
    endtask

    task damage_player;
        begin
            if (hearts != 0 && grace == 0) begin
                hearts <= hearts - 1'b1;
                grace <= HIT_GRACE;
                if (hearts == 1) mode <= LOST;
            end
        end
    endtask

    always @(posedge clk) begin
        if (reset) begin
            mode <= TITLE;
            step <= WAIT_FRAME;
            slot <= 0;
            rng <= 8'hA7;
            fire_previous <= 0;
            fire_now <= 0;
            spread_now <= 0;
            held <= 0;
            facing <= RIGHT;
            player_x <= 200;
            player_y <= 169;
            hearts <= 5;
            seconds_tens <= 6;
            seconds_ones <= 0;
            score_tens <= 0;
            score_ones <= 0;
            tick_count <= 0;
            spawn_wait <= 0;
            boss_wait <= 0;
            grace <= 0;
            shot_wait <= 0;
            flash_time <= 0;
            next_group <= 0;
            launch_index <= 0;
            boss_active <= 0;
            boss_aim <= 0;
            boss_aim_x <= 0;
            boss_aim_y <= 0;
            bolt_dir <= 0;
            mobs_active <= 0;
            mobs_fast <= 0;
            shots_active <= 0;
            bolts_active <= 0;
            for (k=0; k<4; k=k+1) begin
                enemy_x[k] <= 0; enemy_y[k] <= 0;
                enemy_hp[k] <= 0; enemy_light[k] <= 0;
            end
            for (k=0; k<12; k=k+1) begin
                shot_x[k] <= 0; shot_y[k] <= 0; shot_dir[k] <= 0; shot_age[k] <= 0;
            end
            for (k=0; k<3; k=k+1) begin
                bolt_x[k] <= 0; bolt_y[k] <= 0;
            end
        end else begin
            case (step)
                WAIT_FRAME: if (frame_tick) begin
                    fire_previous <= fire;
                    if (mode != PLAY) begin
                        if (fire && !fire_previous) begin
                            mode <= PLAY;
                            facing <= RIGHT;
                            player_x <= 200; player_y <= 169;
                            hearts <= 5;
                            score_tens <= 0; score_ones <= 0;
                            seconds_tens <= 6; seconds_ones <= 0;
                            tick_count <= 0;
                            spawn_wait <= TICKS_PER_SECOND/2;
                            boss_wait <= BOSS_PERIOD;
                            grace <= 0; shot_wait <= 0; flash_time <= 0;
                            next_group <= 0;
                            boss_active <= 0;
                            mobs_active <= 0; mobs_fast <= 0;
                            shots_active <= 0; bolts_active <= 0;
                        end
                    end else begin
                        held <= buttons;
                        fire_now <= fire;
                        spread_now <= spread;
                        step <= MOVE;
                    end
                end
                MOVE: begin
                    rng <= {rng[6:0],rng[7]^rng[5]^rng[4]^rng[3]};
                    player_x <= advance(player_x,MIN_X,MAX_X,2,held[0],held[1]);
                    player_y <= advance(player_y,MIN_Y,MAX_Y,2,held[2],held[3]);
                    if (held[0] != held[1]) facing <= held[0] ? RIGHT : LEFT;
                    else if (held[2] != held[3]) facing <= held[2] ? DOWN : UP;
                    if (grace != 0) grace <= grace - 1'b1;
                    if (shot_wait != 0) shot_wait <= shot_wait - 1'b1;
                    if (flash_time != 0) flash_time <= flash_time - 1'b1;
                    if (spawn_wait != 0) spawn_wait <= spawn_wait - 1'b1;
                    if (boss_active && boss_wait != 0) boss_wait <= boss_wait - 1'b1;
                    slot <= 0;
                    step <= MOBS;
                    if (tick_count == TICKS_PER_SECOND-1) begin
                        tick_count <= 0;
                        if (seconds_tens == 0 && seconds_ones == 1) begin
                            seconds_ones <= 0;
                            mode <= LOST;
                            step <= WAIT_FRAME;
                        end else if (seconds_ones == 0) begin
                            seconds_tens <= seconds_tens - 1'b1;
                            seconds_ones <= 9;
                        end else seconds_ones <= seconds_ones - 1'b1;
                    end else tick_count <= tick_count + 1'b1;
                end
                MOBS: begin
                    work_x <= enemy_x[mob_slot];
                    work_y <= enemy_y[mob_slot];
                    step <= MOB_READ;
                end
                MOB_READ: begin
                    delta_x <= distance(work_x,player_x);
                    delta_y <= distance(work_y,player_y);
                    step <= MOB_MOVE;
                end
                MOB_MOVE: begin
                    if (mobs_active[mob_slot]) begin
                        if (enemy_light[mob_slot] != 0)
                            enemy_light[mob_slot] <= enemy_light[mob_slot] - 1'b1;
                        if (!(boss_active && mob_slot==0 && boss_warning)) begin
                            if (delta_x >= delta_y && delta_x != 0)
                                enemy_x[mob_slot] <= advance(work_x,MIN_X,MAX_X,mob_speed,
                                    player_x>work_x,player_x<work_x);
                            if (delta_y >= delta_x && delta_y != 0)
                                enemy_y[mob_slot] <= advance(work_y,MIN_Y,MAX_Y,mob_speed,
                                    player_y>work_y,player_y<work_y);
                        end
                    end
                    if (slot == 3) begin slot <= 0; step <= SPAWN; end
                    else begin slot <= slot + 1'b1; step <= MOBS; end
                end
                SPAWN: begin
                    if (!boss_active && seconds_tens == 3 && seconds_ones == 0) begin
                        boss_active <= 1;
                        boss_wait <= BOSS_PERIOD;
                        mobs_active <= 4'b0001;
                        mobs_fast <= 0;
                        enemy_x[0] <= player_x < 200 ? 370 : 29;
                        enemy_y[0] <= 164;
                        enemy_hp[0] <= 12;
                        enemy_light[0] <= 0;
                        slot <= 0;
                        step <= SHOTS;
                    end else if (spawn_wait == 0 &&
                                 ((!boss_active && !mobs_active[mob_slot]) ||
                                  (boss_active && slot != 0 && !mobs_active[mob_slot]))) begin
                        // Spawn along the arena edge furthest from the player.
                        enemy_x[mob_slot] <= rng[0] ? (player_x < 200 ? MAX_X : MIN_X) :
                                                     {1'b0,1'b0,rng[7:1]} + 9'd136;
                        enemy_y[mob_slot] <= rng[0] ? {2'd0,rng[7:1]} + 9'd93 :
                                                     (player_y < 169 ? MAX_Y : MIN_Y);
                        enemy_hp[mob_slot] <= rng[2] ? 2 : 1;
                        enemy_light[mob_slot] <= 0;
                        mobs_fast[mob_slot] <= rng[2];
                        mobs_active[mob_slot] <= 1;
                        spawn_wait <= boss_active ? 2*TICKS_PER_SECOND : TICKS_PER_SECOND + {4'd0,rng[7:4]};
                        slot <= 0;
                        step <= SHOTS;
                    end else if (slot == 3) begin
                        slot <= 0;
                        step <= SHOTS;
                    end else slot <= slot + 1'b1;
                end
                SHOTS: begin
                    work_x <= shot_x[slot]; work_y <= shot_y[slot]; work_dir <= shot_dir[slot];
                    step <= SHOT_ADVANCE;
                end
                SHOT_ADVANCE: begin
                    next_x <= shot_next_x; next_y <= shot_next_y;
                    step <= SHOT_COMPARE;
                end
                SHOT_COMPARE: begin
                    target_hit <= hit; target_slot <= hit_slot;
                    step <= SHOT_APPLY;
                end
                SHOT_APPLY: begin
                    if (shots_active[slot]) begin
                        if (target_hit) begin
                            shots_active[slot] <= 0;
                            enemy_light[target_slot] <= 5;
                            if (enemy_hp[target_slot] == 1) begin
                                mobs_active[target_slot] <= 0;
                                enemy_hp[target_slot] <= 0;
                                add_point();
                                if (boss_active && target_slot == 0) begin
                                    boss_active <= 0;
                                    bolts_active <= 0;
                                    mode <= CLEAR;
                                end
                            end else enemy_hp[target_slot] <= enemy_hp[target_slot] - 1'b1;
                        end else if (shot_age[slot]==0 || next_x==0 || next_x==399 ||
                                     next_y==40 || next_y==299) begin
                            shots_active[slot] <= 0;
                        end else begin
                            shot_x[slot] <= next_x; shot_y[slot] <= next_y;
                            shot_age[slot] <= shot_age[slot] - 1'b1;
                        end
                    end
                    if (slot == 11) begin slot <= 0; launch_index <= 0; step <= FIRE_PLAYER; end
                    else begin slot <= slot + 1'b1; step <= SHOTS; end
                    if (shots_active[slot] && target_hit && boss_active && target_slot==0 && enemy_hp[0]==1)
                        step <= WAIT_FRAME;
                end
                FIRE_PLAYER: begin
                    if (fire_now && shot_wait == 0) begin
                        next_x <= player_shot_x;
                        next_y <= player_shot_y;
                        step <= FIRE_LANES;
                    end else step <= BOLTS;
                end
                FIRE_LANES: begin
                        shots_active[firing_slot] <= spread_now || launch_index == 1;
                        shot_x[firing_slot] <= spread_now ? lane_x : next_x;
                        shot_y[firing_slot] <= spread_now ? lane_y : next_y;
                        shot_dir[firing_slot] <= facing;
                        shot_age[firing_slot] <= spread_now ? 22 : 34;
                        if (launch_index == 2) begin
                            shot_wait <= spread_now ? 22 : 9;
                            next_group <= next_group + 1'b1;
                            flash_time <= 3;
                            step <= BOLTS;
                        end else launch_index <= launch_index + 1'b1;
                end
                BOLTS: begin
                    work_x <= bolt_x[mob_slot]; work_y <= bolt_y[mob_slot];
                    step <= BOLT_MOVE;
                end
                BOLT_MOVE: begin
                    next_x <= bolt_next_x; next_y <= bolt_next_y;
                    step <= BOLT_APPLY;
                end
                BOLT_APPLY: begin
                    if (bolts_active[mob_slot]) begin
                        bolt_x[mob_slot] <= next_x; bolt_y[mob_slot] <= next_y;
                        if (next_x==0 || next_x==399 || next_y==40 || next_y==299)
                            bolts_active[mob_slot] <= 0;
                        if (near_axis(next_x,player_x,9'd8) && near_axis(next_y,player_y,9'd8)) begin
                            bolts_active[mob_slot] <= 0;
                            damage_player();
                        end
                    end
                    if (slot == 2) begin slot <= 0; step <= FIRE_BOSS; end
                    else begin slot <= slot + 1'b1; step <= BOLTS; end
                end
                FIRE_BOSS: begin
                    if (boss_active && boss_wait == WARNING_TICKS) begin
                        boss_aim <= toward_player;
                        boss_aim_x <= enemy_x[0];
                        boss_aim_y <= enemy_y[0];
                    end
                    if (boss_active && boss_wait == 0) begin
                        for (k=0; k<3; k=k+1) begin
                            bolt_x[k] <= advance(boss_aim_x,0,399,13,boss_aim[1] && k==2,boss_aim[1] && k==0);
                            bolt_y[k] <= advance(boss_aim_y,40,299,13,!boss_aim[1] && k==2,!boss_aim[1] && k==0);
                        end
                        bolt_dir <= boss_aim;
                        bolts_active <= 3'b111;
                        boss_wait <= BOSS_PERIOD;
                    end
                    step <= CONTACT;
                end
                CONTACT: begin
                    work_x <= enemy_x[mob_slot];
                    work_y <= enemy_y[mob_slot];
                    step <= CONTACT_READ;
                end
                CONTACT_READ: begin
                    if (mobs_active[mob_slot] && near_axis(work_x,player_x,9'd12) &&
                        near_axis(work_y,player_y,9'd13))
                        damage_player();
                    if (slot == 3) step <= WAIT_FRAME;
                    else begin slot <= slot + 1'b1; step <= CONTACT; end
                end
                default: step <= WAIT_FRAME;
            endcase
        end
    end
endmodule
