`timescale 1ns/1ps
module nexys_video_top #(
    parameter integer DEPTH = 16
) (
    input  logic clk,
    input  logic cpu_resetn,
    input  logic [1:0] sw,
    output logic [7:0] led
);
    (* ASYNC_REG = "TRUE" *) logic [1:0] reset_sync = 2'b11;
    (* ASYNC_REG = "TRUE" *) logic [1:0] sw_meta, sw_sync;
    logic rst;
    logic [26:0] heartbeat;
    logic [127:0] in_data;
    logic in_valid, in_ready, done, error;
    logic [31:0] best_bid, best_ask;
    logic best_bid_valid, best_ask_valid;
    logic test_busy, test_pass, test_fail;
    logic [15:0] cycles, first_add;
    logic counting, captured;

    always_ff @(posedge clk or negedge cpu_resetn) begin
        if (!cpu_resetn)
            reset_sync <= 2'b11;
        else
            reset_sync <= {reset_sync[0], 1'b0};
    end
    assign rst = reset_sync[1];

    always_ff @(posedge clk) begin
        sw_meta <= sw;
        sw_sync <= sw_meta;
        if (rst)
            heartbeat <= 0;
        else
            heartbeat <= heartbeat + 1'b1;
    end

    market_demo_controller demo (
        .clk(clk), .rst(rst),
        .in_data(in_data), .in_valid(in_valid), .in_ready(in_ready),
        .done(done), .error(error),
        .best_bid(best_bid), .best_ask(best_ask),
        .best_bid_valid(best_bid_valid), .best_ask_valid(best_ask_valid),
        .test_busy(test_busy), .test_pass(test_pass), .test_fail(test_fail)
    );

    market_top #(.DEPTH(DEPTH)) engine (
        .clk(clk), .rst(rst),
        .in_data(in_data), .in_valid(in_valid), .in_ready(in_ready),
        .busy(), .done(done), .error(error),
        .best_bid(best_bid), .best_ask(best_ask),
        .best_bid_valid(best_bid_valid), .best_ask_valid(best_ask_valid)
    );

    // Capture the latency of the first ADD. The handshake is cycle zero.
    always_ff @(posedge clk) begin
        if (rst) begin
            cycles <= 0;
            counting <= 0;
            captured <= 0;
            first_add <= 0;
        end else if (in_valid && in_ready && !captured) begin
            counting <= 1;
        end else if (counting && done) begin
            first_add <= cycles;
            counting <= 0;
            captured <= 1;
        end else if (counting) begin
            cycles <= cycles + 1'b1;
        end
    end

    always @* begin
        case (sw_sync)
            2'b01: led = first_add[7:0];
            2'b10: led = first_add[15:8];
            default: led = {4'b0, test_busy, test_fail, test_pass, heartbeat[26]};
        endcase
    end
endmodule
