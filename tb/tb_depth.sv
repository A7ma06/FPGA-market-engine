`timescale 1ns/1ps
module tb_depth #(parameter integer DEPTH = 16);
    logic clk = 0;
    logic rst = 1;
    logic [127:0] in_data = 0;
    logic in_valid = 0;
    wire in_ready, busy, done, error;
    wire [31:0] best_bid, best_ask;
    wire best_bid_valid, best_ask_valid;

    always #5 clk = ~clk;
    market_top #(.DEPTH(DEPTH)) dut (.*);

    task automatic send(input logic [1:0] kind, input int id, price, expected_bid,
                        input logic expected_error);
        if (in_ready !== 1)
            $fatal(1, "Not ready for ID %0d", id);
        in_data = {kind, 8'd1, id, price, 32'd10, 21'd0, 1'b1};
        in_valid = 1;
        @(negedge clk);
        in_valid = 0;
        while (!done) @(negedge clk);
        if (error !== expected_error || best_bid !== expected_bid ||
            best_bid_valid !== 1 || best_ask_valid !== 0)
            $fatal(1, "Unexpected result for ID %0d at depth %0d", id, DEPTH);
        @(negedge clk);
    endtask

    initial begin
        repeat (3) @(negedge clk);
        rst = 0;
        @(negedge clk);
        for (int i = 1; i <= DEPTH; i++)
            send(0, i, i, i, 0);
        send(0, DEPTH + 1, 999, DEPTH, 1);       // Full book
        send(1, DEPTH, 0, DEPTH - 1, 0);         // Cancel final slot
        send(0, DEPTH + 1, 999, 999, 0);         // Reuse it
        send(2, DEPTH + 1, 0, DEPTH - 1, 0);     // Full trade
        $display("PASS: depth %0d, fill, overflow, cancel, reuse and trade", DEPTH);
        $finish;
    end

    initial begin
        repeat ((DEPTH + 6) * (2 * DEPTH + 10)) @(posedge clk);
        $fatal(1, "Depth test timed out");
    end
endmodule
