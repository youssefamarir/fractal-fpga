// Pixel-clock side: fills the back buffer, scans out the front buffer at
// 640x480, and swaps the two only during vertical blanking (no tearing).
`timescale 1ns/1ps
module vga_display #(
    parameter int H = 320, V = 240, AW = $clog2(H*V),
    parameter PALETTE = "palette.mem"
)(
    input  logic          clk, rst,
    input  logic          in_valid,
    output logic          in_ready,
    input  logic [AW-1:0] in_addr,
    input  logic [7:0]    in_iter,
    output logic          swap,              // pulses when a finished frame goes live
    output logic          hsync, vsync, de,
    output logic [3:0]    r, g, b
);
    localparam int HA = 640, HF = 16, HS = 96, HT = 800;
    localparam int VA = 480, VF = 10, VS = 2,  VT = 525;

    (* ram_style = "block" *) logic [7:0] buf0 [0:H*V-1];
    (* ram_style = "block" *) logic [7:0] buf1 [0:H*V-1];
    logic [11:0] palette [0:255];
    initial $readmemh(PALETTE, palette);

    // Fill the back buffer
    logic front, frame_full, wr;
    logic [AW:0] count;
    assign in_ready = !frame_full;
    assign wr = in_valid && in_ready;

    // Register FIFO data before the block RAMs. It comes from memory written on
    // the other clock, and an address changing near the clock edge can corrupt a
    // block RAM even when write enable is low.
    logic wr0, wr1;
    logic [AW-1:0] waddr;
    logic [7:0] wdata;
    always_ff @(posedge clk) begin
        wr0 <= wr &&  front && !rst;
        wr1 <= wr && !front && !rst;
        if (wr) begin waddr <= in_addr; wdata <= in_iter; end
    end
    always_ff @(posedge clk) if (wr0) buf0[waddr] <= wdata;
    always_ff @(posedge clk) if (wr1) buf1[waddr] <= wdata;

    // Scan
    logic [9:0] hc, vc;
    logic [AW-1:0] raddr;
    assign swap = frame_full && hc == 0 && vc == VA;

    always_ff @(posedge clk) begin
        if (rst) begin
            hc <= '0; vc <= '0; front <= 1'b0; frame_full <= 1'b0; count <= '0;
        end else begin
            if (hc == HT-1) begin
                hc <= '0; vc <= (vc == VT-1) ? '0 : vc + 1'b1;
            end else hc <= hc + 1'b1;

            if (swap) begin
                front <= ~front; frame_full <= 1'b0; count <= '0;
            end else if (wr) begin
                count <= count + 1'b1;
                if (count == H*V-1) frame_full <= 1'b1;
            end
        end
    end

    // Read pipeline: address -> BRAM -> bank mux -> palette (sync delayed to match)
    logic [7:0] q0, q1, idx;
    logic [3:0] de_d, hs_d, vs_d;
    always_ff @(posedge clk) begin
        raddr <= AW'((vc >> 1) * H + (hc >> 1));
        q0 <= buf0[raddr];
        q1 <= buf1[raddr];
        idx <= front ? q1 : q0;
        {r, g, b} <= de_d[2] ? palette[idx] : 12'h000;
        de_d <= {de_d[2:0], hc < HA && vc < VA};
        hs_d <= {hs_d[2:0], !(hc >= HA+HF && hc < HA+HF+HS)};
        vs_d <= {vs_d[2:0], !(vc >= VA+VF && vc < VA+VF+VS)};
    end
    assign de = de_d[3];
    assign hsync = hs_d[3];
    assign vsync = vs_d[3];
endmodule
