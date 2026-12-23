// Barrel-threaded Mandelbrot engine.
//
// z = z^2 + c has a feedback loop, so a deep pipeline would normally sit mostly
// idle. Here the pipeline is a ring of 8 stages holding 8 independent pixels:
// every clock, one of them completes an iteration. A pixel leaves the ring when
// it escapes (|z| > 2) or reaches MAX_ITER, and a new one takes its slot in the
// same cycle.
//
// The one-entry input buffer matters: the dispatcher visits engines on a fixed
// rotation, and without the buffer a rotation period equal to the ring length
// would always meet the same slot and leave the other seven empty.
`timescale 1ns/1ps
module mandel_engine #(
    parameter int W = 25,              // signed fixed point, W-FRAC integer bits
    parameter int FRAC = 21,
    parameter int AW = 17,             // pixel address width
    parameter int MAX_ITER = 255
)(
    input  logic                clk, rst,
    input  logic                in_valid,
    output logic                in_ready,
    input  logic signed [W-1:0] in_cx, in_cy,
    input  logic [AW-1:0]       in_addr,
    output logic                out_valid,
    input  logic                out_ready,
    output logic [AW-1:0]       out_addr,
    output logic [7:0]          out_iter
);
    localparam int L = 8;
    localparam logic signed [2*W:0] FOUR = (2*W+1)'(4) <<< (2*FRAC);

    typedef struct packed {
        logic signed [W-1:0] cx, cy;
        logic [AW-1:0]       addr;
        logic [7:0]          iter;
        logic                done;
    } thread_t;

    thread_t             t [0:L-1];
    logic                v [0:L-1];
    logic signed [W-1:0] x0, y0, x1, y1, x6, y6, x7, y7;
    (* use_dsp = "yes" *) logic signed [2*W-1:0] xx2, yy2, xy2;
    logic signed [2*W-1:0] xx3, yy3, xy3, xx4, yy4, xy4, xy5;
    logic signed [2*W:0]   sum5, diff5;
    logic                  esc6;

    // Ring exit / entry. A finished pixel keeps circling if the output is busy.
    logic leave, slot_free, h_valid;
    logic signed [W-1:0] h_cx, h_cy;
    logic [AW-1:0]       h_addr;
    assign leave    = v[L-1] && t[L-1].done && (!out_valid || out_ready);
    assign slot_free = !v[L-1] || leave;
    assign in_ready  = !h_valid;

    always_ff @(posedge clk) begin
        if (in_ready) begin
            h_cx <= in_cx; h_cy <= in_cy; h_addr <= in_addr;
        end

        // Stage 0: recirculate or accept a new pixel
        if (slot_free) begin
            x0 <= '0; y0 <= '0;
            t[0] <= '{cx: h_cx, cy: h_cy, addr: h_addr, iter: 8'd0, done: 1'b0};
        end else begin
            x0 <= x7; y0 <= y7;
            t[0] <= t[L-1];
        end

        // Stages 1-4: three multipliers, registers get absorbed into DSP48s
        x1  <= x0;    y1  <= y0;
        xx2 <= x1*x1; yy2 <= y1*y1; xy2 <= x1*y1;
        xx3 <= xx2;   yy3 <= yy2;   xy3 <= xy2;
        xx4 <= xx3;   yy4 <= yy3;   xy4 <= xy3;

        // Stage 5: |z|^2 and Re(z^2) at full precision
        sum5 <= xx4 + yy4; diff5 <= xx4 - yy4; xy5 <= xy4;

        // Stage 6: escape test and next z
        esc6 <= sum5 > FOUR;
        x6   <= $signed(diff5[FRAC   +: W]) + t[5].cx;
        y6   <= $signed(xy5  [FRAC-1 +: W]) + t[5].cy;   // 2xy

        // Stage 7: retire or count
        x7 <= x6; y7 <= y6;

        for (int i = 1; i < L; i++) t[i] <= t[i-1];
        if (!t[6].done) begin
            if (esc6) t[7].done <= 1'b1;
            else begin
                t[7].iter <= t[6].iter + 8'd1;
                t[7].done <= (t[6].iter == 8'(MAX_ITER-1));
            end
        end

        if (leave) begin
            out_addr <= t[L-1].addr;
            out_iter <= t[L-1].iter;
        end

        if (rst) begin
            for (int i = 0; i < L; i++) v[i] <= 1'b0;
            out_valid <= 1'b0;
            h_valid <= 1'b0;
        end else begin
            h_valid <= in_ready ? in_valid : !slot_free;
            v[0] <= slot_free ? h_valid : 1'b1;
            for (int i = 1; i < L; i++) v[i] <= v[i-1];
            if (leave)          out_valid <= 1'b1;
            else if (out_ready) out_valid <= 1'b0;
        end
    end
endmodule
