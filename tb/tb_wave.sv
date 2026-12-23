// Short burst through the async FIFO; logs signal changes for the README waveform.
`timescale 1ns/1ps
module tb_wave;
    logic wclk = 0, rclk = 0, wrst = 1, rrst = 1, wr_en = 0, rd_en = 0, full, empty;
    logic [7:0] wdata = 8'hA0, rdata;
    int fd;
    always #5   wclk = ~wclk;
    always #8.5 rclk = ~rclk;
    async_fifo #(.DW(8), .AW(3)) dut (.*);
    always @(posedge wclk) if (wr_en && !full) wdata <= wdata + 1;
    always @(wclk, rclk, wr_en, full, wdata, rd_en, empty, rdata, dut.wgray, dut.wgray_r2, dut.rgray)
        if ($realtime >= 100) $fstrobe(fd, "%0.1f,%b,%b,%b,%h,%b,%b,%b,%b,%b,%h,%b", $realtime, wclk, wr_en, full,
                 wdata, dut.wgray, rclk, dut.wgray_r2, rd_en, empty, empty ? 8'h00 : rdata, dut.rgray);
    initial begin
        fd = $fopen("wave.csv", "w");
        $fwrite(fd, "t,wclk,wr_en,full,wdata,wptr_gray,rclk,wptr_sync,rd_en,empty,rdata,rptr_gray\n");
        #90 @(posedge wclk) wrst <= 0; @(posedge rclk) rrst <= 0;
        repeat (2) @(posedge wclk); wr_en <= 1;
        repeat (11) @(posedge wclk); 
        @(posedge rclk) rd_en <= 1;
        repeat (4) @(posedge wclk); wr_en <= 0;
        #220 $fclose(fd); $finish;
    end
endmodule
