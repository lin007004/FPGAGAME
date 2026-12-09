`timescale 1ns/1ps
module picture_tb;
    reg clk=0;
    reg [8:0] x=0,y=0;
    reg [1:0] mode=0;
    wire [11:0] rgb;
    always #5 clk=~clk;
    riot_display display(
        .clk(clk),.x(x),.y(y),.visible(1'b1),.hs(1'b0),.vs(1'b0),
        .mode(mode),.facing(2'd0),.player_x(9'd200),.player_y(9'd169),
        .hearts(3'd4),.seconds_tens(4'd2),.seconds_ones(4'd7),
        .score_tens(4'd0),.score_ones(4'd8),.player_flash(1'b0),.muzzle(1'b1),
        .boss_active(mode==1),.boss_warning(mode==1),.boss_health(4'd9),
        .mobs_active(4'b0011),.mobs_fast(4'b0010),.mobs_flash(4'd0),
        .mobs_x({9'd0,9'd0,9'd119,9'd297}),.mobs_y({9'd0,9'd0,9'd221,9'd169}),
        .shots_active(12'h003),.shots_x({90'd0,9'd258,9'd243}),.shots_y({90'd0,9'd166,9'd166}),
        .bolts_active(3'b011),.bolts_x({9'd0,9'd272,9'd272}),.bolts_y({9'd0,9'd179,9'd189}),
        .rgb(rgb)
    );
    integer f, px, py;
    task capture(input [255:0] path);
        begin
            f=$fopen(path,"wb");
            if (f==0) $fatal(1,"Could not open simulated frame file");
            $fwrite(f,"P6\n400 300\n255\n");
            for(py=0;py<300;py=py+1) begin
                for(px=0;px<400;px=px+1) begin
                    @(negedge clk); x=px; y=py;
                    repeat(3) @(negedge clk);
                    if ((^rgb)===1'bx) $fatal(1,"Unexpected unknown RGB pixels");
                    $fwrite(f,"%c%c%c",{rgb[11:8],rgb[11:8]},{rgb[7:4],rgb[7:4]},{rgb[3:0],rgb[3:0]});
                end
            end
            $fclose(f);
        end
    endtask
    initial begin
        capture("../build/sim/title.ppm");
        mode=1;
        capture("../build/sim/battle.ppm");
        mode=2;
        capture("../build/sim/clear.ppm");
        $display("PASS title, battle and clear frame captures");
        $finish;
    end
endmodule
