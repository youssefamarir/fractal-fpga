// Render domain -> async FIFO -> pixel domain, with a toggle synchronizer
// carrying "frame shown, render the next one" back the other way.
`timescale 1ns/1ps
module mandel_system #(
    parameter int N = 8, H = 320, V = 240,
    parameter PALETTE = "palette.mem"
)(
    input  logic       clk_render, clk_pixel, arst,
    output logic       hsync, vsync, de,
    output logic [3:0] r, g, b
);
    localparam int W = 25, FRAC = 21, AW = $clog2(H*V);

    // Reset: asserts asynchronously, releases synchronously in each domain
    (* ASYNC_REG = "TRUE" *) logic [2:0] rr = '1, rp = '1;
    always_ff @(posedge clk_render or posedge arst) if (arst) rr <= '1; else rr <= {rr[1:0], 1'b0};
    always_ff @(posedge clk_pixel  or posedge arst) if (arst) rp <= '1; else rp <= {rp[1:0], 1'b0};
    logic rst_r, rst_p;
    assign rst_r = rr[2];
    assign rst_p = rp[2];

    logic swap, swap_tgl;
    (* ASYNC_REG = "TRUE" *) logic [1:0] tgl_s;
    logic tgl_q, next;
    always_ff @(posedge clk_pixel) if (rst_p) swap_tgl <= 1'b0; else swap_tgl <= swap_tgl ^ swap;
    always_ff @(posedge clk_render)
        if (rst_r) begin tgl_s <= '0; tgl_q <= 1'b0; next <= 1'b0; end
        else begin
            tgl_s <= {tgl_s[0], swap_tgl};
            tgl_q <= tgl_s[1];
            next  <= tgl_q ^ tgl_s[1];
        end

    logic start, issuing, res_valid, full, empty, pop_ready;
    logic signed [W-1:0] x0, y0, step;
    logic [AW-1:0] res_addr, f_addr;
    logic [7:0] res_iter, f_iter;

    zoom_ctrl #(.W(W), .FRAC(FRAC), .H(H), .V(V)) u_zoom (
        .clk(clk_render), .rst(rst_r), .next, .start, .x0, .y0, .step);

    mandel_renderer #(.W(W), .FRAC(FRAC), .H(H), .V(V), .N(N)) u_render (
        .clk(clk_render), .rst(rst_r), .start, .x0, .y0, .step, .issuing,
        .res_valid, .res_ready(!full), .res_addr, .res_iter);

    async_fifo #(.DW(AW+8), .AW(5)) u_fifo (
        .wclk(clk_render), .wrst(rst_r), .wr_en(res_valid), .wdata({res_addr, res_iter}), .full,
        .rclk(clk_pixel),  .rrst(rst_p), .rd_en(pop_ready), .rdata({f_addr, f_iter}),     .empty);

    vga_display #(.H(H), .V(V), .PALETTE(PALETTE)) u_vga (
        .clk(clk_pixel), .rst(rst_p),
        .in_valid(!empty), .in_ready(pop_ready), .in_addr(f_addr), .in_iter(f_iter),
        .swap, .hsync, .vsync, .de, .r, .g, .b);
endmodule
