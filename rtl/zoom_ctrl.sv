// Chooses the view for each frame: zooms ~6% per frame, then starts over.
`timescale 1ns/1ps
module zoom_ctrl #(
    parameter int W = 25, FRAC = 21, H = 320, V = 240,
    parameter real CENTER_X = -0.743643,
    parameter real CENTER_Y =  0.131825,
    parameter int  FIRST_STEP = 22937,       // 3.5 / 320 in Q4.21
    parameter int  LAST_STEP  = 32
)(
    input  logic                clk, rst,
    input  logic                next,        // one-cycle request for a new frame
    output logic                start,
    output logic signed [W-1:0] x0, y0, step
);
    localparam logic signed [W-1:0] CX = W'($rtoi(CENTER_X * (2.0**FRAC)));
    localparam logic signed [W-1:0] CY = W'($rtoi(CENTER_Y * (2.0**FRAC)));

    logic boot, go1, go2;
    logic signed [W-1:0] half_w, half_h;

    always_ff @(posedge clk) begin
        if (rst) begin
            boot <= 1'b1; go1 <= 1'b0; go2 <= 1'b0; start <= 1'b0;
            step <= W'(FIRST_STEP);
        end else begin
            boot <= 1'b0;
            if (next) step <= (step <= LAST_STEP) ? W'(FIRST_STEP) : step - (step >>> 4);
            go1 <= boot || next; go2 <= go1; start <= go2;
        end
        half_w <= W'(step * (H/2));
        half_h <= W'(step * (V/2));
        x0 <= CX - half_w;
        y0 <= CY + half_h;
    end
endmodule
