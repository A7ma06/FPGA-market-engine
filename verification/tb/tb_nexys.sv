`timescale 1ns/1ps
module tb_nexys #(parameter integer DEPTH = 16);
    logic clk = 0;
    logic cpu_resetn = 0;
    logic [1:0] sw = 0;
    wire [7:0] led;
    logic [15:0] latency;

    always #5 clk = ~clk;
    nexys_video_top #(.DEPTH(DEPTH)) dut (.*);

    initial begin
        repeat (2) begin
            cpu_resetn = 0;
            sw = 0;
            repeat (4) @(negedge clk);
            cpu_resetn = 1;
            repeat (6 * (2 * DEPTH + 10)) @(negedge clk);
            if (led[3:1] !== 3'b001)
                $fatal(1, "Board replay failed at depth %0d", DEPTH);
            sw = 1;
            repeat (3) @(negedge clk);
            latency[7:0] = led;
            sw = 2;
            repeat (3) @(negedge clk);
            latency[15:8] = led;
            if (latency !== 2 * DEPTH + 3)
                $fatal(1, "Incorrect first ADD latency %0d", latency);
        end
        $display("PASS: depth %0d, two board replays, first ADD %0d cycles", DEPTH, latency);
        $finish;
    end
endmodule
