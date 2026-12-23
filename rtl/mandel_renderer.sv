// Walks the image, deals pixels to N engines and merges their results.
// Results come out of order; each one carries its framebuffer address.
`timescale 1ns/1ps
module mandel_renderer #(
    parameter int W = 25, FRAC = 21,
    parameter int H = 320, V = 240,
    parameter int AW = $clog2(H*V),
    parameter int N = 8,               // number of engines, power of two
    parameter int MAX_ITER = 255
)(
    input  logic                clk, rst,
    input  logic                start,
    input  logic signed [W-1:0] x0, y0,      // top-left corner
    input  logic signed [W-1:0] step,        // distance between pixels
    output logic                issuing,
    output logic                res_valid,
    input  logic                res_ready,
    output logic [AW-1:0]       res_addr,
    output logic [7:0]          res_iter
);
    localparam int NW = (N > 1) ? $clog2(N) : 1;

    logic signed [W-1:0]  cx, cy, x_left, dstep;
    logic [AW-1:0]        addr;
    logic [$clog2(H)-1:0] col;
    logic [$clog2(V)-1:0] row;
    logic [NW-1:0]        deal, pick;

    logic [N-1:0]  e_in_ready, e_out_valid;
    logic [AW-1:0] e_addr [N];
    logic [7:0]    e_iter [N];
    logic          take;

    assign take = issuing && e_in_ready[deal];

    always_ff @(posedge clk) begin
        if (rst) begin
            issuing <= 1'b0; deal <= '0;
        end else begin
            deal <= (N > 1) ? deal + 1'b1 : '0;
            if (start && !issuing) begin
                issuing <= 1'b1;
                cx <= x0; cy <= y0; x_left <= x0; dstep <= step;
                addr <= '0; col <= '0; row <= '0;
            end else if (take) begin
                addr <= addr + 1'b1;
                if (col == H-1) begin
                    col <= '0; row <= row + 1'b1;
                    cx <= x_left; cy <= cy - dstep;
                    if (row == V-1) issuing <= 1'b0;
                end else begin
                    col <= col + 1'b1;
                    cx  <= cx + dstep;
                end
            end
        end
    end

    for (genvar i = 0; i < N; i++) begin : g_eng
        mandel_engine #(.W(W), .FRAC(FRAC), .AW(AW), .MAX_ITER(MAX_ITER)) u_eng (
            .clk, .rst,
            .in_valid (issuing && deal == NW'(i)),
            .in_ready (e_in_ready[i]),
            .in_cx    (cx), .in_cy(cy), .in_addr(addr),
            .out_valid(e_out_valid[i]),
            .out_ready(pick == NW'(i) && (!res_valid || res_ready)),
            .out_addr (e_addr[i]), .out_iter(e_iter[i])
        );
    end

    // Round-robin merge into one registered output
    always_ff @(posedge clk) begin
        if (rst) begin
            res_valid <= 1'b0; pick <= '0;
        end else if (!res_valid || res_ready) begin
            res_valid <= e_out_valid[pick];
            pick      <= (N > 1) ? pick + 1'b1 : '0;
        end
        if (!res_valid || res_ready) begin
            res_addr <= e_addr[pick];
            res_iter <= e_iter[pick];
        end
    end
endmodule
