`timescale 1ns/1ps
// Recreate the 1024-sample window. Two synchroniser edges follow reset release.
module ila_window;
    logic clk = 0, cpu_resetn = 0;
    wire [7:0] led;
    nexys_video_top dut(.clk(clk), .cpu_resetn(cpu_resetn), .sw(2'b00), .led(led));
    always #5 clk = ~clk;
    integer n;
    initial begin
        repeat (4) @(negedge clk);
        $display("sample,accept,done,error,bid,ask,bid_valid,ask_valid,pass,fail,op,id,qty");
        for (n = 0; n < 1024; n = n+1) begin
            if (n == 30) cpu_resetn = 1;
            @(posedge clk);
            $display("%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d", n,
                dut.in_valid && dut.in_ready, dut.done, dut.error, dut.best_bid, dut.best_ask,
                dut.best_bid_valid, dut.best_ask_valid, dut.test_pass, dut.test_fail,
                dut.in_data[127:126], dut.in_data[117:86], dut.in_data[53:22]);
            @(negedge clk);
        end
        if (!dut.test_pass) $fatal(1, "Replay failed");
        $finish(0);
    end
endmodule
