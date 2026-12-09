`timescale 1ns/1ps
module riot_display (
    input wire clk,
    input wire [8:0] x,y,
    input wire visible, hs,vs,
    input wire [1:0] mode, facing,
    input wire [8:0] player_x,player_y,
    input wire [2:0] hearts,
    input wire [3:0] seconds_tens,seconds_ones,score_tens,score_ones,
    input wire player_flash,muzzle,boss_active,boss_warning,
    input wire [3:0] boss_health,mobs_active,mobs_fast,mobs_flash,
    input wire [35:0] mobs_x,mobs_y,
    input wire [11:0] shots_active,
    input wire [107:0] shots_x,shots_y,
    input wire [2:0] bolts_active,
    input wire [26:0] bolts_x,bolts_y,
    output reg [11:0] rgb,
    output reg out_hs, out_vs
);
    // A 400x300 logical canvas is sampled twice in each direction.
    // Four 32x32 sprite cells store RGB444 plus an explicit opacity bit.
    reg [12:0] sprites [0:4095];
    initial $readmemh("sprites.mem", sprites);

    function in_rect;
        input [8:0] px,py;
        input integer l,t,r,b;
        begin in_rect = px>=l && px<r && py>=t && py<b; end
    endfunction

    wire [8:0] px = x + 9'd16 - player_x;
    wire [8:0] py = y + 9'd16 - player_y;
    wire [3:0] mob_box;
    wire [3:0] mob_in_shape;
    wire [19:0] local_x, local_y;
    wire [11:0] shot_pixel;
    wire [2:0] bolt_pixel;
    genvar i;
    generate for (i=0;i<4;i=i+1) begin: boxes
        wire [8:0] dx=x+9'd16-mobs_x[9*i+:9];
        wire [8:0] dy=y+9'd16-mobs_y[9*i+:9];
        // Trim the transparent perimeter so adjacent mobs remain readable.
        assign mob_box[i]=mobs_active[i] && dx<32 && dy<32;
        assign mob_in_shape[i] = dx>=5 && dx<27 && dy>=4 && dy<28;
        assign local_x[5*i+:5]=dx[4:0];
        assign local_y[5*i+:5]=dy[4:0];
    end
    for (i=0;i<12;i=i+1) begin: player_shots
        wire [8:0] dx=x+9'd3-shots_x[9*i+:9];
        wire [8:0] dy=y+9'd3-shots_y[9*i+:9];
        assign shot_pixel[i]=shots_active[i] && dx<6 && dy<6;
    end
    for (i=0;i<3;i=i+1) begin: enemy_shots
        wire [8:0] dx=x+9'd4-bolts_x[9*i+:9];
        wire [8:0] dy=y+9'd4-bolts_y[9*i+:9];
        assign bolt_pixel[i]=bolts_active[i] && dx<8 && dy<8 &&
                              (dx>=2 && dx<6 || dy>=2 && dy<6);
    end
    endgenerate

    reg [11:0] address;
    reg use_sprite, white_sprite;
    always @* begin: select_sprite
        address=0;
        use_sprite=0;
        white_sprite=0;
        if (mode==1) begin
            for (integer j=3;j>=0;j=j-1) begin
                if (mob_box[j] && (mob_in_shape[j] || (boss_active && j==0))) begin
                    address={boss_active && j==0 ? 2'd3 : mobs_fast[j] ? 2'd2 : 2'd1,
                        local_y[j*5+:5],local_x[j*5+:5]};
                    use_sprite=1;
                    white_sprite=mobs_flash[j] || (boss_active && j==0 && boss_warning && x[1]);
                end
            end
        end
        if ((mode==1 || mode==0) && px<32 && py<32 &&
            (mode==0 || (px>=6 && px<26 && py>=5 && py<27))) begin
            address={2'd0,py[4:0],facing==1 ? ~px[4:0] : px[4:0]};
            use_sprite=1;
            white_sprite=player_flash;
        end
    end

    function [34:0] glyph;
        input [7:0] ch;
        begin
            case (ch)
                "A":glyph={5'b01110,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                "C":glyph={5'b01111,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b01111};
                "D":glyph={5'b11110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b11110};
                "E":glyph={5'b11111,5'b10000,5'b10000,5'b11110,5'b10000,5'b10000,5'b11111};
                "G":glyph={5'b01111,5'b10000,5'b10000,5'b10111,5'b10001,5'b10001,5'b01111};
                "H":glyph={5'b10001,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                "I":glyph={5'b01110,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b01110};
                "L":glyph={5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b11111};
                "M":glyph={5'b10001,5'b11011,5'b10101,5'b10101,5'b10001,5'b10001,5'b10001};
                "N":glyph={5'b10001,5'b11001,5'b10101,5'b10011,5'b10001,5'b10001,5'b10001};
                "O":glyph={5'b01110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                "P":glyph={5'b11110,5'b10001,5'b10001,5'b11110,5'b10000,5'b10000,5'b10000};
                "R":glyph={5'b11110,5'b10001,5'b10001,5'b11110,5'b10100,5'b10010,5'b10001};
                "S":glyph={5'b01111,5'b10000,5'b10000,5'b01110,5'b00001,5'b00001,5'b11110};
                "T":glyph={5'b11111,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100};
                "U":glyph={5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                "V":glyph={5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01010,5'b00100};
                "W":glyph={5'b10001,5'b10001,5'b10001,5'b10101,5'b10101,5'b11011,5'b10001};
                "Y":glyph={5'b10001,5'b10001,5'b01010,5'b00100,5'b00100,5'b00100,5'b00100};
                "0":glyph={5'b01110,5'b10001,5'b10011,5'b10101,5'b11001,5'b10001,5'b01110};
                "1":glyph={5'b00100,5'b01100,5'b00100,5'b00100,5'b00100,5'b00100,5'b01110};
                "2":glyph={5'b01110,5'b10001,5'b00001,5'b00110,5'b01000,5'b10000,5'b11111};
                "3":glyph={5'b11110,5'b00001,5'b00001,5'b01110,5'b00001,5'b00001,5'b11110};
                "4":glyph={5'b00010,5'b00110,5'b01010,5'b10010,5'b11111,5'b00010,5'b00010};
                "5":glyph={5'b11111,5'b10000,5'b10000,5'b11110,5'b00001,5'b00001,5'b11110};
                "6":glyph={5'b01110,5'b10000,5'b10000,5'b11110,5'b10001,5'b10001,5'b01110};
                "7":glyph={5'b11111,5'b00001,5'b00010,5'b00100,5'b01000,5'b01000,5'b01000};
                "8":glyph={5'b01110,5'b10001,5'b10001,5'b01110,5'b10001,5'b10001,5'b01110};
                "9":glyph={5'b01110,5'b10001,5'b10001,5'b01111,5'b00001,5'b00001,5'b01110};
                default:glyph=0;
            endcase
        end
    endfunction

    reg [7:0] character;
    reg [2:0] glyph_x,glyph_y;
    reg [8:0] tx;
    reg [8:0] ty;
    reg [127:0] message;
    reg [11:0] text_color;
    always @* begin
        message=0;
        tx=0; ty=0; glyph_x=7; glyph_y=7;
        text_color=12'hde9;
        if (mode==0 && in_rect(x,y,128,88,256,116)) begin
            message="RIOT    ";
            tx=x-128; ty=y-88;
            glyph_x=tx[4:2]; glyph_y=ty[4:2];
            text_color=12'hfd8;
            character=message[({5'd0,~tx[7:5]}<<3)+:8];
        end else if (mode>=2 && in_rect(x,y,112,108,272,136)) begin
            message=mode==2 ? "CLEAR   " : " DOWN   ";
            tx=x-112; ty=y-108;
            glyph_x=tx[4:2]; glyph_y=ty[4:2];
            text_color=mode==2 ? 12'hbd9 : 12'hf98;
            character=message[({5'd0,~tx[7:5]}<<3)+:8];
        end else if (mode!=1 && in_rect(x,y,82,221,338,235)) begin
            message="  PRESS START   ";
            tx=x-82; ty=y-221;
            glyph_x=tx[3:1]; glyph_y=ty[3:1];
            character=message[({4'd0,~tx[7:4]}<<3)+:8];
        end else if (in_rect(x,y,186,10,218,24)) begin
            character=x<202 ? ("0"+seconds_tens) : ("0"+seconds_ones);
            tx=x-186; ty=y-10;
            glyph_x=tx[3:1]; glyph_y=ty[3:1];
            text_color=12'hfec;
        end else if (in_rect(x,y,352,10,384,24)) begin
            character=x<368 ? ("0"+score_tens) : ("0"+score_ones);
            glyph_x=x[3:1];
            ty=y-10;
            glyph_y=ty[3:1];
            text_color=12'hfd8;
        end else character=0;
    end

    reg [11:0] backdrop, overlay;
    reg paint_overlay;
    wire on_road = in_rect(x,y,133,37,267,294);
    wire on_lane = in_rect(x,y,198,37,202,294) && y[4:0]<12;
    wire [8:0] hdist = x-9'd16;
    wire [2:0] heart_slot = hdist[6:4];
    wire [3:0] heart_x = hdist[3:0];
    wire [3:0] heart_y = y[3:0]-4'd10;
    wire [8:0] gx = x + 9'd24 - player_x;
    wire [8:0] gy = y + 9'd24 - player_y;
    wire weapon_pixel = gx<48 && gy<48 &&
        ((facing==0 && gx>=31 && gx<43 && gy>=21 && gy<25) ||
         (facing==1 && gx>=5 && gx<17 && gy>=21 && gy<25) ||
         (facing==2 && gy>=32 && gy<43 && gx>=22 && gx<26) ||
         (facing==3 && gy>=5 && gy<16 && gx>=22 && gx<26));
    wire flash_pixel = gx<48 && gy<48 &&
        ((facing==0 && gx>=43 && gx<47 && gy>=20 && gy<26) ||
         (facing==1 && gx>=1 && gx<5 && gy>=20 && gy<26) ||
         (facing==2 && gy>=43 && gy<47 && gx>=21 && gx<27) ||
         (facing==3 && gy>=1 && gy<5 && gx>=21 && gx<27));
    always @* begin
        backdrop=12'h123;
        overlay=0;
        paint_overlay=0;
        if (in_rect(x,y,6,36,394,294)) begin
            backdrop=on_road ? 12'h234 : 12'h345;
            if (x[4:0]==0 || y[4:0]==0) backdrop=on_road?12'h233:12'h344;
            if (x==132 || x==267) backdrop=12'h567;
            if (on_lane) backdrop=12'h575;
            if ((x<128 || x>=272) && y[5:0]>=6'd40 && y[5:0]<6'd49 && x[3:0]<10)
                backdrop=12'h687;
        end
        if (mode!=1 && in_rect(x,y,62,76,338,245)) begin
            backdrop=12'h134;
            if (x==62 || x==337 || y==76 || y==244) backdrop=12'h687;
            else if (y==81 || y==239) backdrop=12'h356;
        end
        if (x>=16 && x<96 && y>=10 && y<22 &&
            ((heart_y<3 && ((heart_x>=2 && heart_x<5)||(heart_x>=7 && heart_x<10))) ||
             (heart_y>=3 && heart_y<6 && heart_x>=1 && heart_x<11) ||
             (heart_y>=6 && heart_y<10 && heart_x>=heart_y-4 && heart_x<16-heart_y))) begin
            backdrop=heart_slot<hearts ? 12'he8a : 12'h456;
        end
        if (y==32) backdrop=12'h465;
        if (boss_active && x>=104 && x<296 && y>=37 && y<41) begin
            backdrop=12'h555;
            if (x < 9'd104 + {1'b0,boss_health,4'd0}) backdrop=boss_warning ? 12'hfd7 : 12'hc76;
        end
        if (mode==1) begin
            if (weapon_pixel) begin overlay=12'hbcb; paint_overlay=1; end
            if (|(shot_pixel)) begin overlay=12'hfd9; paint_overlay=1; end
            if (|(bolt_pixel)) begin overlay=12'hf86; paint_overlay=1; end
            if (muzzle && flash_pixel) begin overlay=12'hff9; paint_overlay=1; end
        end
    end

    // Pipeline coordinates, ROM pixels and all visibility/sync signals together.
    reg [11:0] addr_1, base_1, over_1, ink_1;
    reg [7:0] ch_1;
    reg [2:0] cx_1,cy_1;
    reg spr_1,white_1,overlay_1,vis_1,hs_1,vs_1;
    reg [11:0] base_2, over_2, ink_2;
    reg [12:0] sprite_2;
    reg [34:0] char_2;
    reg [5:0] char_bit_2;
    reg char_ok_2,spr_2,white_2,overlay_2,vis_2,hs_2,vs_2;
    always @(posedge clk) begin
        addr_1<=address; base_1<=backdrop; over_1<=overlay;
        ch_1<=character; cx_1<=glyph_x; cy_1<=glyph_y; ink_1<=text_color;
        spr_1<=use_sprite; white_1<=white_sprite;overlay_1<=paint_overlay;
        vis_1<=visible; hs_1<=hs; vs_1<=vs;

        sprite_2<=sprites[addr_1]; base_2<=base_1; over_2<=over_1;
        char_2<=glyph(ch_1); char_bit_2<=6'd34 - {3'd0,cy_1,2'b00} - cy_1 - cx_1;
        char_ok_2<=cx_1<5 && cy_1<7; ink_2<=ink_1;
        spr_2<=spr_1; white_2<=white_1; overlay_2<=overlay_1;
        vis_2<=vis_1; hs_2<=hs_1; vs_2<=vs_1;

        out_hs<=hs_2; out_vs<=vs_2;
        if (!vis_2) rgb<=0;
        else if (char_ok_2 && char_2[char_bit_2]) rgb<=ink_2;
        else if (overlay_2) rgb<=over_2;
        else if (spr_2 && sprite_2[12]) rgb<=white_2 ? 12'hffd : sprite_2[11:0];
        else rgb<=base_2;
    end
endmodule
