`timescale 1ns/1ps
module core_tb;
    reg clk=0, reset=1, frame_tick=0, fire=0, spread=0;
    reg [3:0] buttons=0, aim=0;
    reg [2:0] choice=0;
    wire [2:0] mode,facing;
    wire [9:0] player_x,player_y,spawn_x,spawn_y;
    wire [2:0] player_pose;
    wire [11:0] mobs_pose;
    wire spawn_preview;
    wire [2:0] hearts;
    wire [3:0] seconds_tens,seconds_ones,score_tens,score_ones,boss_health;
    wire [3:0] mobs_active,mobs_warning,level;
    wire [11:0] shots_active;
    wire [6:0] bolts_active;
    wire boss_active,boss_warning;
    always #5 clk=~clk;
    riot_core #(.TICKS_PER_SECOND(24)) dut(
        .clk(clk),.reset(reset),.frame_tick(frame_tick),.buttons(buttons),.aim(aim),.choice(choice),
        .fire(fire),.spread(spread),.mode(mode),.player_x(player_x),.player_y(player_y),
        .facing(facing),.hearts(hearts),.seconds_tens(seconds_tens),
        .seconds_ones(seconds_ones),.score_tens(score_tens),.score_ones(score_ones),
        .boss_health(boss_health),.mobs_active(mobs_active),.shots_active(shots_active),
        .bolts_active(bolts_active),.boss_active(boss_active),.boss_warning(boss_warning),
        .mobs_warning(mobs_warning),.level(level),.player_pose(player_pose),.mobs_pose(mobs_pose),
        .spawn_preview(spawn_preview),.spawn_x(spawn_x),.spawn_y(spawn_y)
    );

    task step_frame;
        begin
            @(negedge clk); frame_tick=1;
            @(negedge clk); frame_tick=0;
            repeat(192) @(negedge clk);
            if (dut.step!==0) $fatal(1,"Game update did not finish within one blanking period");
        end
    endtask
    task clean_start;
        begin
            @(negedge clk); reset=1; fire=0; buttons=0; spread=0; aim=0; choice=0;
            repeat (4) @(negedge clk);
            reset=0;
            if (mode!==0 || hearts!==5) $fatal(1,"Reset state");
            fire=1;step_frame();fire=0;
            if (mode!==1 || {seconds_tens,seconds_ones}!==8'h60)
                $fatal(1,"Start state");
        end
    endtask


    reg seen_warning,seen_bolts;
    reg [9:0] arrival_x,arrival_y;
    reg [2:0] walk_pose;
    initial begin
        clean_start();
        buttons=4'b0001; step_frame();
        if (player_x!==321 || facing!==0) $fatal(1,"Right movement");
        buttons=4'b1000; step_frame();
        if (player_y!==222 || facing!==3) $fatal(1,"Up movement");
        buttons=0;
        repeat(18) step_frame();
        if (shots_active!==0) $fatal(1,"Fired without button");
        fire=1; spread=1; step_frame();
        if (shots_active!==12'b111 || dut.shot_x[2]+20!==dut.shot_x[0])
            $fatal(1,"Spread lanes");
        repeat (23) step_frame();
        if ((|shots_active[5:3])!==1) $fatal(1,"Hold-to-fire did not fire again");

        clean_start();
        buttons=4'b1001; aim=4'b0110; fire=1; step_frame();
        if (player_x!==321 || player_y!==223 || facing!==5 || dut.shot_dir[1]!==5)
            $fatal(1,"Independent diagonal movement and fire");
        buttons=0; fire=0; step_frame();
        if (dut.shot_x[1]!==303 || dut.shot_y[1]!==241)
            $fatal(1,"Diagonal projectile did not advance on both axes");

        clean_start();
        buttons=4'b0001;
        step_frame();
        walk_pose=player_pose;
        repeat (7) step_frame();
        if (player_pose==walk_pose || player_x!==332) $fatal(1,"Walk cadence and animation");
        repeat (202) step_frame();
        if (player_x!==623) $fatal(1,"Player could not reach the new east boundary");
        buttons=0;
        repeat (4) step_frame();
        if (player_pose!==0) $fatal(1,"Player walk did not settle back into idle");

        clean_start();
        repeat (23) step_frame();
        if (spawn_preview || mobs_active!=0) $fatal(1,"Enemy arrived before opening delay");
        step_frame();
        if (!spawn_preview || mobs_active!=0) $fatal(1,"No warning before the first enemy");
        arrival_x=spawn_x; arrival_y=spawn_y;
        repeat (17) step_frame();
        if (!spawn_preview || mobs_active!=0 || spawn_x!=arrival_x || spawn_y!=arrival_y)
            $fatal(1,"Spawn warning moved or expired early");
        step_frame();
        if (spawn_preview || mobs_active!==4'b0001 || dut.enemy_x[0]!=arrival_x || dut.enemy_y[0]!=arrival_y)
            $fatal(1,"First enemy did not appear at its marked spot");
        repeat(30) step_frame();
        if (spawn_preview || mobs_active!==4'b0001 || mobs_pose[2:0]==0)
            $fatal(1,"Inter-spawn delay or enemy walk state");

        // Set up a small encounter, then apply real shot and contact updates.
        clean_start();
        dut.mobs_active=4'b0001; dut.enemy_x[0]=349; dut.enemy_y[0]=224;
        dut.enemy_hp[0]=1;
        fire=1;
        repeat (6) step_frame();
        if (score_ones!==1 || mobs_active[0]!==0) $fatal(1,"Hit did not award exactly one point");
        fire=0;
        dut.mobs_active=4'b0001; dut.enemy_x[0]=player_x; dut.enemy_y[0]=player_y;
        dut.enemy_hp[0]=2;
        step_frame();
        if (hearts!==4) $fatal(1,"Contact damage");
        repeat(7) step_frame();
        if (hearts!==4) $fatal(1,"Contact ignored invulnerability");

        clean_start();
        dut.spawn_wait=250;
        dut.mobs_active=4'b0011;
        dut.enemy_x[0]=342; dut.enemy_y[0]=224;
        dut.enemy_x[1]=365; dut.enemy_y[1]=224;
        buttons=4'b0001;
        repeat(15) step_frame();
        if (dut.enemy_x[0]-player_x<20 || dut.enemy_x[1]-dut.enemy_x[0]<22)
            $fatal(1,"Player and enemies interpenetrated");

        clean_start();
        dut.mobs_active=4'b0011; dut.mobs_ranged=4'b0001; dut.mobs_fast=4'b0010;
        dut.enemy_x[0]=390; dut.enemy_y[0]=224; dut.enemy_cooldown[0]=16;
        dut.enemy_x[1]=254; dut.enemy_y[1]=224; dut.enemy_cooldown[1]=16;
        step_frame();
        if (mobs_warning[1:0]!==2'b11 || bolts_active!==0 || mobs_pose[5:0]!=={3'd5,3'd5})
            $fatal(1,"Ordinary enemy telegraphs");
        repeat (15) step_frame();
        if (bolts_active[3]!==1 || dut.bolt_dir[3]!==1 || dut.bolt_x[3]!==390 || mobs_pose[2:0]!==6)
            $fatal(1,"Ranged enemy did not fire toward its locked target");
        if (dut.enemy_x[1]!==262 || mobs_pose[5:3]!==6) $fatal(1,"Rush enemy did not dash after the warning");
        repeat(31) step_frame();
        if (hearts!==4 || bolts_active[3]!==0) $fatal(1,"Ranged bolt did not damage the player");

        clean_start();
        dut.mobs_active=4'b0001; dut.enemy_x[0]=349; dut.enemy_y[0]=224;
        dut.enemy_hp[0]=1; dut.experience=1;
        fire=1; repeat (6) step_frame(); fire=0;
        if (mode!==4 || score_ones!==1 || dut.experience!==0)
            $fatal(1,"A kill at the experience threshold did not open the draft");
        buttons=4'b0001; repeat (26) step_frame();
        if (mode!==4 || player_x!==320 || dut.tick_count>=24 || seconds_tens!==6 || seconds_ones!==0)
            $fatal(1,"The upgrade draft did not pause gameplay");
        choice=3'b001; step_frame(); choice=0;
        if (mode!==1 || level!==2 || (dut.offer_left==0 ? dut.power!==2 : !dut.long_range))
            $fatal(1,"Draft selection did not apply the displayed upgrade");
        step_frame();
        if (player_x<=320) $fatal(1,"Gameplay did not resume");

        // Reserve the first mob for the boss and run the warning-to-shot sequence.
        clean_start();
        dut.seconds_tens=3; dut.seconds_ones=0;
        step_frame();
        if (!boss_active || boss_health!==12) $fatal(1,"Boss did not enter at 30 seconds");
        seen_warning=0; seen_bolts=0;
        repeat(75) begin
            step_frame();
            if (boss_warning) seen_warning=1;
            if (bolts_active[2:0]!=0) begin
                if (!seen_warning) $fatal(1,"Boss fired without warning");
                seen_bolts=1;
            end
        end
        if (!seen_bolts) $fatal(1,"Boss did not fire");
        dut.enemy_hp[0]=1; dut.enemy_x[0]=player_x+29; dut.enemy_y[0]=player_y;
        dut.mobs_active=4'b0001;
        fire=1;
        repeat(7) step_frame();
        if (mode!==2 || boss_active!==0 || score_ones!==1 || bolts_active!==0)
            $fatal(1,"Defeating the boss did not win");
        fire=0;step_frame();fire=1;step_frame();fire=0;
        if (mode!==1 || score_ones!==0 || hearts!==5 || shots_active!==0 || mobs_active!==0)
            $fatal(1,"Restart did not clear run state");

        dut.seconds_tens=0; dut.seconds_ones=1;
        repeat(24) step_frame();
        if (mode!==3 || seconds_ones!==0) $fatal(1,"Timeout did not lose");
        clean_start();
        dut.hearts=1; dut.mobs_active=1; dut.enemy_x[0]=player_x; dut.enemy_y[0]=player_y;
        step_frame();
        if (mode!==3 || hearts!==0) $fatal(1,"Last heart did not end the game");
        $display("PASS core movement, independent aim, hold-fire, collision, rush, ranged damage, upgrade draft, boss and restart");
        $finish;
    end
endmodule
