// Renders frames of the zoom and compares every pixel with the reference model.
// Checks that each pixel arrives exactly once, with random output stalls.
//   +first=N +last=N +stride=N   frames of the zoom sequence
//   +stall=P                     percent of cycles with the output blocked
//   +dump=PREFIX                 write each frame to PREFIXnnn.txt
`timescale 1ns/1ps
module tb_renderer;
    import golden_pkg::*;
    parameter int H = 160, V = 120, N = 8;
    localparam int AW = $clog2(H*V);
    localparam int BASE = 22937 * 320 / H;

    logic clk = 0, rst = 1, start = 0, issuing, res_valid, res_ready = 0;
    logic signed [24:0] x0, y0, step;
    logic [AW-1:0] res_addr;
    logic [7:0] res_iter;
    always #2.5 clk = ~clk;
    mandel_renderer #(.H(H), .V(V), .N(N)) dut (.*);

    int first = 0, last = 0, stride = 1, stall = 0;
    int errors = 0, got, s, exp, fd, r, c;
    longint cyc = 0, t0, iters, sum_cyc = 0, sum_it = 0;
    logic [7:0] img [0:H*V-1];
    bit seen [0:H*V-1];
    string prefix, fname;
    bit dump, ok;

    always @(posedge clk) begin
        cyc++;
        res_ready <= $urandom_range(0, 99) >= stall;
        if (!rst && res_valid && res_ready) begin
            if (res_addr >= H*V || seen[res_addr]) begin
                errors++; $display("bad or repeated address %0d", res_addr);
            end else begin seen[res_addr] = 1; img[res_addr] = res_iter; end
            got++;
        end
    end

    initial begin
        ok = $value$plusargs("first=%d", first);
        last = first;
        ok = $value$plusargs("last=%d", last);
        ok = $value$plusargs("stride=%d", stride);
        ok = $value$plusargs("stall=%d", stall);
        dump = $value$plusargs("dump=%s", prefix);
        repeat (10) @(posedge clk); rst <= 0;
        s = 22937;
        for (int f = 0; f <= last; f++) begin
            if (f >= first && (f - first) % stride == 0) begin
                got = 0; iters = 0;
                foreach (seen[i]) seen[i] = 0;
                step <= 25'(s * 320 / H);
                x0 <= 25'(fix(-0.743643) - longint'(s * 320 / H) * (H/2));
                y0 <= 25'(fix( 0.131825) + longint'(s * 320 / H) * (V/2));
                @(posedge clk); start <= 1; @(posedge clk); start <= 0; t0 = cyc;
                while (got < H*V && cyc - t0 < 5_000_000) @(posedge clk);
                if (got < H*V) begin errors++; $display("frame %0d timeout, %0d pixels", f, got); end
                t0 = cyc - t0;
                repeat (50) @(posedge clk);
                if (got != H*V) begin errors++; $display("frame %0d: %0d pixels", f, got); end
                for (int i = 0; i < H*V; i++) begin
                    r = i / H; c = i % H;
                    exp = golden(longint'(x0) + longint'(step)*c, longint'(y0) - longint'(step)*r, 255);
                    iters += exp;
                    if (img[i] !== 8'(exp)) begin
                        errors++;
                        if (errors < 10) $display("frame %0d (%0d,%0d): got %0d expected %0d", f, c, r, img[i], exp);
                    end
                end
                sum_cyc += t0; sum_it += iters;
                $display("frame %0d: %0d cycles, %0d iterations, %0.2f iterations/clock", f, t0, iters, real'(iters)/t0);
                if (dump) begin
                    $sformat(fname, "%s%03d.txt", prefix, f);
                    fd = $fopen(fname, "w");
                    for (int i = 0; i < H*V; i++) $fwrite(fd, "%h%s", img[i], (i % H == H-1) ? "\n" : " ");
                    $fclose(fd);
                end
            end
            s = next_step(s);
        end
        $display("%s tb_renderer %0dx%0d stall=%0d%%: %0.2f iterations/clock, %0d errors",
                 errors ? "FAIL" : "PASS", H, V, stall, real'(sum_it)/sum_cyc, errors);
        $finish;
    end
endmodule
