`timescale 1ns/1ps
module replay_trace;
    logic clk = 0, cpu_resetn = 0;
    wire [7:0] led;
    nexys_video_top dut(.clk(clk), .cpu_resetn(cpu_resetn), .sw(2'b00), .led(led));
    always #5 clk = ~clk;
    integer n = 0;
    initial begin
        $display("sample,accept,done,error,bid,ask,bid_valid,ask_valid,pass,fail,op,id,qty");
        repeat (4) @(negedge clk);
        cpu_resetn = 1;
        repeat (245) @(negedge clk);
        if (!dut.test_pass) $fatal(1,"Replay failed");
        $finish(0);
    end
    always @(posedge clk) if (!dut.rst && cpu_resetn) begin
        $display("%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d", n,
            dut.in_valid && dut.in_ready, dut.done, dut.error, dut.best_bid, dut.best_ask,
            dut.best_bid_valid, dut.best_ask_valid, dut.test_pass, dut.test_fail,
            dut.in_data[127:126], dut.in_data[117:86], dut.in_data[53:22]);
        n = n+1;
    end
endmodule
