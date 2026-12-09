`timescale 1ns/1ps
module vga_scan (
    input  wire clk,
    input  wire reset,
    output reg [10:0] scan_x,
    output reg [9:0] scan_y,
    output wire hsync,
    output wire vsync,
    output wire visible,
    output wire frame_tick
);
    // VESA 800x600 at 72 Hz. A clock enable supplies 50 MHz pixel steps.
    reg half_pixel = 0;
    assign visible = scan_x < 800 && scan_y < 600;
    assign hsync = scan_x >= 856 && scan_x < 976;
    assign vsync = scan_y >= 637 && scan_y < 643;
    assign frame_tick = !reset && half_pixel && scan_x == 0 && scan_y == 600;

    always @(posedge clk) begin
        if (reset) begin
            half_pixel <= 0;
            scan_x <= 0;
            scan_y <= 0;
        end else begin
            half_pixel <= !half_pixel;
            if (half_pixel) begin
                if (scan_x == 1039) begin
                    scan_x <= 0;
                    scan_y <= scan_y == 665 ? 10'd0 : scan_y + 1'b1;
                end else begin
                    scan_x <= scan_x + 1'b1;
                end
            end
        end
    end
endmodule
