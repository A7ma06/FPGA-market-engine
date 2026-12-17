`timescale 1ns/1ps
module BUFG(input wire I, output wire O);
    assign O = I;
endmodule
module MMCME2_BASE #(
    parameter real CLKIN1_PERIOD=0,
    parameter integer DIVCLK_DIVIDE=1,
    parameter real CLKFBOUT_MULT_F=0,
    parameter real CLKOUT0_DIVIDE_F=0
)(input wire CLKIN1,RST,PWRDWN,CLKFBIN, output wire CLKFBOUT, output reg CLKOUT0=0, LOCKED=0);
    localparam real VCO = (1000.0/CLKIN1_PERIOD)*CLKFBOUT_MULT_F/DIVCLK_DIVIDE;
    initial if (VCO<600 || VCO>1200) $fatal(1,"VCO out of bounds");
    assign CLKFBOUT=CLKIN1;
    always #(500.0*CLKOUT0_DIVIDE_F/VCO) CLKOUT0 = ~CLKOUT0;
    integer count=0;
    always @(posedge CLKIN1) begin
        if (RST || PWRDWN) begin count<=0; LOCKED<=0; end
        else if (count<8) count<=count+1;
        else LOCKED<=1;
    end
endmodule

module test_fast #(parameter integer MHZ=125);
    logic clk=0, cpu_resetn=0;
    logic [1:0] sw=0;
    wire [7:0] led;
    always #5 clk=~clk;
    fast_top #(.MHZ(MHZ)) dut(.*);
    real start,diff;
    initial begin
        repeat(2) begin
            cpu_resetn=0;
            sw=0;
            repeat(10) @(negedge clk);
            cpu_resetn=1;
            repeat(3) @(negedge clk);
            if (MHZ!=100 && dut.board.rst!==1) $fatal(1,"early release");
            wait(dut.locked);
            @(negedge dut.engine_clk);
            start=$realtime;
            @(negedge dut.engine_clk);
            diff=$realtime-start-1000.0/MHZ;
            if (diff>0.002 || diff< -0.002) $fatal(1,"wrong ratio");
            repeat(320) @(negedge dut.engine_clk);
            if(led[3:1]!==3'b001) $fatal(1,"board replay failed");
            sw=1;
            repeat(3) @(negedge dut.engine_clk);
            if(led!==35) $fatal(1,"cycle counter failed");
        end
        $display("PASS: %d MHz clock model, reset, 2 replays and 35 cycles",MHZ);
        $finish;
    end
    initial #12000 $fatal(1,"timeout");
endmodule
