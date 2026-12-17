`timescale 1ns/1ps
module fast_top #(
    parameter integer DEPTH = 16,
    parameter integer MHZ = 125
) (
    input  wire clk,
    input  wire cpu_resetn,
    input  wire [1:0] sw,
    output wire [7:0] led
);
    wire engine_clk, locked;

    generate
        if (MHZ == 100) begin : direct
            assign engine_clk = clk;
            assign locked = cpu_resetn;
        end else begin : faster
            // Preserve the previous 125 and 150 MHz ratios. At intermediate
            // steps, 100 / 5 * (52,54,56,58) / 8 gives 130,135,140,145 MHz.
            localparam integer INPUT_DIV = (MHZ > 125 && MHZ < 150) ? 5 : 1;
            localparam real DIVIDE = (MHZ == 150) ? 6.0 : 8.0;
            localparam real MULTIPLY = MHZ * DIVIDE * INPUT_DIV / 100.0;

            wire feedback, feedback_buf, clk_out;
            MMCME2_BASE #(
                .CLKIN1_PERIOD(10.0),
                .DIVCLK_DIVIDE(INPUT_DIV),
                .CLKFBOUT_MULT_F(MULTIPLY),
                .CLKOUT0_DIVIDE_F(DIVIDE)
            ) mmcm (
                .CLKIN1(clk), .RST(!cpu_resetn), .PWRDWN(1'b0),
                .CLKFBOUT(feedback), .CLKFBIN(feedback_buf),
                .CLKOUT0(clk_out), .LOCKED(locked)
            );

            BUFG fb_buf (.I(feedback), .O(feedback_buf));
            BUFG clk_buf (.I(clk_out), .O(engine_clk));
        end
    endgenerate

    // In MMCM mode the button resets the MMCM. Only LOCKED feeds the
    // asynchronous reset synchroniser. In bypass mode use the button directly.
    nexys_video_top #(.DEPTH(DEPTH)) board (
        .clk(engine_clk), .cpu_resetn(locked),
        .sw(sw), .led(led)
    );
endmodule
