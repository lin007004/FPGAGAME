`timescale 1ns/1ps
module core_tb;
    reg clk=0, reset=1, frame_tick=0, fire=0, spread=0;
    reg [3:0] buttons=0;
    wire [1:0] mode,facing;
    wire [8:0] player_x,player_y;
    wire [2:0] hearts;
    wire [3:0] seconds_tens,seconds_ones,score_tens,score_ones,boss_health;
    wire [3:0] mobs_active;
    wire [11:0] shots_active;
    wire [2:0] bolts_active;
    wire boss_active,boss_warning;
    always #5 clk=~clk;
    riot_core #(.TICKS_PER_SECOND(24)) dut(
        .clk(clk),.reset(reset),.frame_tick(frame_tick),.buttons(buttons),
        .fire(fire),.spread(spread),.mode(mode),.player_x(player_x),.player_y(player_y),
        .facing(facing),.hearts(hearts),.seconds_tens(seconds_tens),
        .seconds_ones(seconds_ones),.score_tens(score_tens),.score_ones(score_ones),
        .boss_health(boss_health),.mobs_active(mobs_active),.shots_active(shots_active),
        .bolts_active(bolts_active),.boss_active(boss_active),.boss_warning(boss_warning)
    );

    task step_frame;
        begin
            @(negedge clk); frame_tick=1;
            @(negedge clk); frame_tick=0;
            repeat(100) @(negedge clk);
            if (dut.step!==0) $fatal(1,"Game update did not finish within one blanking period");
        end
    endtask
    task clean_start;
        begin
            @(negedge clk); reset=1; fire=0; buttons=0; spread=0;
            repeat (4) @(negedge clk);
            reset=0;
            if (mode!==0 || hearts!==5) $fatal(1,"Reset state");
            fire=1;step_frame();fire=0;
            if (mode!==1 || {seconds_tens,seconds_ones}!==8'h60)
                $fatal(1,"Start state");
        end
    endtask


    reg seen_warning,seen_bolts;
    initial begin
        clean_start();
        buttons=4'b0001; step_frame();
        if (player_x!==202 || facing!==0) $fatal(1,"Right movement");
        buttons=4'b1000; step_frame();
        if (player_y!==167 || facing!==3) $fatal(1,"Up movement");
        buttons=0;
        repeat(18) step_frame();
        if (shots_active!==0) $fatal(1,"Fired without button");
        fire=1; spread=1; step_frame();
        if (shots_active!==12'b111 || dut.shot_x[0]+18!==dut.shot_x[2])
            $fatal(1,"Spread lanes");
        repeat (23) step_frame();
        if (shots_active[5:3]!==3'b111) $fatal(1,"Hold-to-fire did not fire again");

        // Set up a small encounter, then apply real shot and contact updates.
        clean_start();
        dut.mobs_active=4'b0001; dut.enemy_x[0]=229; dut.enemy_y[0]=169;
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

        // Reserve the first mob for the boss and run the warning-to-shot sequence.
        clean_start();
        dut.seconds_tens=3; dut.seconds_ones=0;
        step_frame();
        if (!boss_active || boss_health!==12) $fatal(1,"Boss did not enter at 30 seconds");
        seen_warning=0; seen_bolts=0;
        repeat(50) begin
            step_frame();
            if (boss_warning) seen_warning=1;
            if (bolts_active!=0) begin
                if (!seen_warning) $fatal(1,"Boss fired without warning");
                seen_bolts=1;
            end
        end
        if (!seen_bolts) $fatal(1,"Boss did not fire");
        dut.enemy_hp[0]=1; dut.enemy_x[0]=player_x+29; dut.enemy_y[0]=player_y;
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
        $display("PASS core start, movement, manual fire, spread, repeat fire, score, damage grace, boss warning, win, restart, timeout and defeat");
        $finish;
    end
endmodule
