// Random traffic across unrelated clocks, checked against a queue.
`timescale 1ns/1ps
module tb_async_fifo;
    parameter int ITEMS = 50000;
    int errors = 0, total_full = 0, total_empty = 0;
    logic [3:0] done = '0;

    // Four clock ratios at once: fast->slow, slow->fast, nearly equal, extreme
    for (genvar g = 0; g < 4; g++) begin : u
        localparam real WP = (g==0) ? 2.5 : (g==1) ? 20.0 : (g==2) ? 5.0  : 2.0;
        localparam real RP = (g==0) ? 20.0 : (g==1) ? 2.7 : (g==2) ? 5.03 : 37.0;
        logic wclk = 0, rclk = 0, wrst = 1, rrst = 1, wr_en = 0, rd_en = 0, full, empty;
        logic [15:0] wdata = 0, rdata, q[$], e;
        int sent = 0, got = 0, duty_w = 50, duty_r = 50;
        always #(WP) wclk = ~wclk;
        always #(RP) rclk = ~rclk;
        async_fifo #(.DW(16), .AW(4)) dut (.*);

        initial begin #29.9ms; if (!done[g]) $display("FIFO %0d stuck: sent=%0d got=%0d queued=%0d wr_en=%b full=%b rd_en=%b empty=%b duty_w=%0d duty_r=%0d", g, sent, got, q.size(), wr_en, full, rd_en, empty, duty_w, duty_r); end
        // Hold reset until both clocks have ticked several times
        initial begin #500; @(posedge wclk); wrst <= 0; end
        initial begin #500; @(posedge rclk); rrst <= 0; end

        always @(posedge wclk) if (!wrst) begin
            if (wr_en && !full) begin q.push_back(wdata); sent++; end
            if (full) total_full++;
            if (sent % 1000 == 0) duty_w = $urandom_range(10, 100);
            wr_en <= (sent < ITEMS) && ($urandom_range(1, 100) <= duty_w);
            wdata <= $urandom;
        end
        always @(posedge rclk) if (!rrst) begin
            if (rd_en && !empty) begin
                if (q.size() == 0) begin errors++; $display("FIFO %0d: read with nothing written", g); end
                else begin
                    e = q.pop_front();
                    if (e !== rdata) begin
                        errors++;
                        if (errors < 10) $display("FIFO %0d item %0d: got %h expected %h", g, got, rdata, e);
                    end
                end
                got++;
            end
            if (empty) total_empty++;
            if (got % 700 == 0) duty_r = $urandom_range(10, 100);
            rd_en <= $urandom_range(1, 100) <= duty_r;
            if (got >= ITEMS && q.size() == 0) done[g] <= 1;
        end
    end

    initial begin
        fork wait (&done); #30ms; join_any
        if (done != 4'hF) begin errors++; $display("timeout, done=%b", done); end
        if (total_full == 0 || total_empty == 0) begin errors++; $display("full/empty never reached"); end
        $display("%s tb_async_fifo: %0d items over 4 clock ratios, full %0d cycles, empty %0d cycles, %0d errors",
                 errors ? "FAIL" : "PASS", 4*ITEMS, total_full, total_empty, errors);
        $finish;
    end
endmodule
