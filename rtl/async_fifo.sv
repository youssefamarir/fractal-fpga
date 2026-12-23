// Dual-clock FIFO. Pointers cross clock domains in Gray code, so only one bit
// changes per increment and a synchronizer can never see a wildly wrong value.
`timescale 1ns/1ps
module async_fifo #(
    parameter int DW = 8,
    parameter int AW = 4               // depth = 2**AW
)(
    input  logic          wclk, wrst,
    input  logic          wr_en,
    input  logic [DW-1:0] wdata,
    output logic          full,

    input  logic          rclk, rrst,
    input  logic          rd_en,
    output logic [DW-1:0] rdata,       // first-word fall-through
    output logic          empty
);
    logic [DW-1:0] mem [0:(1<<AW)-1];

    logic [AW:0] wbin, wgray, wbin_n, wgray_n;
    logic [AW:0] rbin, rgray, rbin_n, rgray_n;
    (* ASYNC_REG = "TRUE" *) logic [AW:0] rgray_w1, rgray_w2;
    (* ASYNC_REG = "TRUE" *) logic [AW:0] wgray_r1, wgray_r2;

    // Write domain
    assign wbin_n  = wbin + (AW+1)'(wr_en && !full);
    assign wgray_n = (wbin_n >> 1) ^ wbin_n;

    always_ff @(posedge wclk)
        if (wr_en && !full) mem[wbin[AW-1:0]] <= wdata;

    always_ff @(posedge wclk) begin
        if (wrst) begin
            wbin <= '0; wgray <= '0; full <= 1'b0;
            rgray_w1 <= '0; rgray_w2 <= '0;
        end else begin
            wbin <= wbin_n; wgray <= wgray_n;
            rgray_w1 <= rgray; rgray_w2 <= rgray_w1;
            // Full: write pointer is exactly one lap ahead (top two Gray bits inverted)
            full <= (wgray_n == {~rgray_w2[AW:AW-1], rgray_w2[AW-2:0]});
        end
    end

    // Read domain
    assign rbin_n  = rbin + (AW+1)'(rd_en && !empty);
    assign rgray_n = (rbin_n >> 1) ^ rbin_n;
    assign rdata   = mem[rbin[AW-1:0]];

    always_ff @(posedge rclk) begin
        if (rrst) begin
            rbin <= '0; rgray <= '0; empty <= 1'b1;
            wgray_r1 <= '0; wgray_r2 <= '0;
        end else begin
            rbin <= rbin_n; rgray <= rgray_n;
            wgray_r1 <= wgray; wgray_r2 <= wgray_r1;
            empty <= (rgray_n == wgray_r2);
        end
    end
endmodule
