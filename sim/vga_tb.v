`timescale 1ns/1ps
module vga_tb;
    reg clk=0, reset=1;
    wire [10:0] x;
    wire [9:0] y;
    wire hs,vs,visible,frame_tick;
    integer active_pixels=0, hsync_pixels=0, vsync_pixels=0, ticks=0, step;
    always #5 clk=~clk;
    vga_scan dut(.clk(clk),.reset(reset),.scan_x(x),.scan_y(y),
      .hsync(hs),.vsync(vs),.visible(visible),.frame_tick(frame_tick));
    initial begin
        repeat(3) @(negedge clk);
        reset=0;
        for(step=0;step<1040*666;step=step+1) begin
            @(negedge clk);
            if(x!==step%1040 || y!==step/1040) $fatal(1,"Scan counters");
            if(visible) active_pixels=active_pixels+1;
            if(hs) hsync_pixels=hsync_pixels+1;
            if(vs) vsync_pixels=vsync_pixels+1;
            if(frame_tick) ticks=ticks+1;
            @(negedge clk);
        end
        if(active_pixels!=800*600 || hsync_pixels!=120*666 ||
           vsync_pixels!=6*1040 || ticks!=1) $fatal(1,"Incorrect scan timing");
        $display("PASS 800x600 active area, sync pulse widths and one update tick per frame");
        $finish;
    end
endmodule
