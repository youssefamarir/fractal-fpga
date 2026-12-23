// Basys 3 top level: 100 MHz in, VGA out. Center button resets.
`timescale 1ns/1ps
module top_basys3 #(parameter real RENDER_DIV = 5.0) (   // 1000 MHz / 5 = 200 MHz
    input  logic       clk100, btnC,
    output logic       Hsync, Vsync,
    output logic [3:0] vgaRed, vgaGreen, vgaBlue
);
    logic fb, fb_b, c_r, c_p, clk_render, clk_pixel, locked;
    MMCME2_BASE #(.CLKIN1_PERIOD(10.0), .CLKFBOUT_MULT_F(10.0), .DIVCLK_DIVIDE(1),
                  .CLKOUT0_DIVIDE_F(RENDER_DIV), .CLKOUT1_DIVIDE(40)) u_mmcm (
        .CLKIN1(clk100), .CLKFBIN(fb_b), .CLKFBOUT(fb), .CLKFBOUTB(),
        .CLKOUT0(c_r), .CLKOUT0B(), .CLKOUT1(c_p), .CLKOUT1B(), .CLKOUT2(), .CLKOUT2B(),
        .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6(),
        .LOCKED(locked), .PWRDWN(1'b0), .RST(btnC));
    BUFG b0 (.I(fb),  .O(fb_b));
    BUFG b1 (.I(c_r), .O(clk_render));
    BUFG b2 (.I(c_p), .O(clk_pixel));

    mandel_system u_sys (.clk_render, .clk_pixel, .arst(!locked),
        .hsync(Hsync), .vsync(Vsync), .de(), .r(vgaRed), .g(vgaGreen), .b(vgaBlue));
endmodule
