`timescale 1ns/1ps
module order_store #(
    parameter integer DEPTH = 16
) (
    input logic clk,
    input logic rst,
    input logic write_enable,
    input logic write_fields,
    input logic [$clog2(DEPTH)-1:0] write_address,
    input logic valid,
    input logic [31:0] order_id,
    input logic [7:0] symbol_id,
    input logic side,
    input logic [31:0] price,
    input logic [31:0] quantity,

    input logic [$clog2(DEPTH)-1:0] search_addr,
    output logic read_valid,
    output logic [31:0] read_order_id,
    output logic [31:0] read_quantity,

    input logic [$clog2(DEPTH)-1:0] scan_addr,
    output logic scan_valid,
    output logic scan_side,
    output logic [31:0] scan_price
);

    logic        valid_mem     [0:DEPTH-1];
    logic [31:0] order_id_mem  [0:DEPTH-1];
    logic [7:0]  symbol_id_mem [0:DEPTH-1];
    logic        side_mem      [0:DEPTH-1];
    logic [31:0] price_mem     [0:DEPTH-1];
    logic [31:0] quantity_mem  [0:DEPTH-1];
    integer i;

always_ff @(posedge clk) begin
    if (rst) begin
        for (i = 0; i < DEPTH; i++)
            valid_mem[i] <= 1'b0;
    end
    else if (write_enable) begin
        valid_mem[write_address] <= valid;
        quantity_mem[write_address] <= quantity;

        // A partial trade keeps the original ID, symbol, side and price.
        if (write_fields) begin
            order_id_mem[write_address] <= order_id;
            symbol_id_mem[write_address] <= symbol_id;
            side_mem[write_address] <= side;
            price_mem[write_address] <= price;
        end
    end
end

// Each counter drives its own fields. Only the valid bits need both reads.
assign read_order_id = order_id_mem[search_addr];
assign read_quantity = quantity_mem[search_addr];
assign read_valid = valid_mem[search_addr];

assign scan_price = price_mem[scan_addr];
assign scan_side = side_mem[scan_addr];
assign scan_valid = valid_mem[scan_addr];

endmodule
