// Whole design with unrelated clocks. Checks VGA timing, then captures a frame
// from the VGA pins and compares every pixel with the reference model.
`timescale 1ns/1ps
module tb_system;
    import golden_pkg::*;
    localparam int H = 320, V = 240;
    logic clk_render = 0, clk_pixel = 0, arst = 1;
    logic hsync, vsync, de;
    logic [3:0] r, g, b;
    always #2.5    clk_render = ~clk_render;
    always #19.861 clk_pixel  = ~clk_pixel;      // 25.175 MHz

    mandel_system dut (.*);

    logic [11:0] pal [0:255];
    logic [11:0] shot [0:640*480-1];
    int errors = 0, n = 0, hper = 0, hlow = 0, pcyc = 0, last_h = 0, last_v = 0, vper = 0, lines = 0;
    int fd, exp, s, full_cycles = 0;
    logic hq = 1, vq = 1, armed = 0;

    // Sync timing
    always @(posedge clk_pixel) if (!arst) begin
        pcyc++;
        hq <= hsync; vq <= vsync;
        if (hq && !hsync) begin
            if (last_h && pcyc - last_h != 800) begin errors++; $display("line length %0d", pcyc-last_h); end
            last_h = pcyc; lines++;
        end
        if (!hq && hsync && last_h && pcyc - last_h != 96) begin errors++; $display("hsync width %0d", pcyc-last_h); end
        if (vq && !vsync) begin
            if (last_v && pcyc - last_v != 800*525) begin errors++; $display("frame length %0d", pcyc-last_v); end
            last_v = pcyc;
        end
        if (!vq && vsync && last_v && pcyc - last_v != 1600) begin errors++; $display("vsync width %0d", pcyc-last_v); end
        if (!de && {r,g,b} != 0) begin errors++; $display("color during blanking"); end
        if (armed && de) begin
            if (n < 640*480) shot[n] = {r, g, b};
            n++;
        end
    end
    always @(posedge clk_render) if (dut.full) full_cycles++;

    // Swaps must only happen during vertical blanking
    always @(posedge clk_pixel) if (!arst && dut.swap && dut.u_vga.vc < 480) begin
        errors++; $display("buffer swap during active video");
    end

    initial begin
        $readmemh("palette.mem", pal);
        #200 arst = 0;
        fork
            @(posedge dut.swap);
            begin #60ms; $display("FAIL tb_system: no frame"); $finish; end
        join_any
        disable fork;
        armed = 1;
        wait (n == 640*480); repeat (200) @(posedge clk_pixel);   // whole visible frame
        armed = 0;
        if (n != 640*480) begin errors++; $display("captured %0d pixels", n); end
        s = 22937;
        fd = $fopen("vga_frame.ppm", "w");
        $fwrite(fd, "P3\n640 480\n15\n");
        for (int y = 0; y < 480; y++) for (int x = 0; x < 640; x++) begin
            exp = golden(fix(-0.743643) - longint'(s)*(H/2) + longint'(s)*(x/2),
                         fix( 0.131825) + longint'(s)*(V/2) - longint'(s)*(y/2), 255);
            if (shot[y*640+x] !== pal[exp]) begin
                errors++;
                if (errors < 10) $display("(%0d,%0d): got %h expected %h", x, y, shot[y*640+x], pal[exp]);
            end
            $fwrite(fd, "%0d %0d %0d\n", shot[y*640+x][11:8], shot[y*640+x][7:4], shot[y*640+x][3:0]);
        end
        $fclose(fd);
        $display("%s tb_system: %0d VGA pixels checked, FIFO full for %0d render clocks, %0d errors",
                 errors ? "FAIL" : "PASS", n, full_cycles, errors);
        $finish;
    end
endmodule
