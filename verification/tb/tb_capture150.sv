`timescale 1ns/1ps
// Simulation-only replacement for the ILA. Sample the same five inputs.
module market_ila(input wire clk, probe0, probe1, input wire [31:0] probe2, probe3,
                  input wire [139:0] probe4);
    integer f, n = -1;
    reg [205:0] samples [0:2047];
    integer i;
    initial f = $fopen("build/ila150_sim.csv","w");
    always @(posedge clk) begin
        if (n < 0 && probe0) n = 32;
        if (n < 0) begin
            for (i=0; i<31; i=i+1) samples[i] = samples[i+1];
            samples[31] = {probe0,probe1,probe2,probe3,probe4};
        end
        if (n >= 0 && n < 2048) begin
            samples[n] = {probe0,probe1,probe2,probe3,probe4};
            if (n == 2047) begin
                $fdisplay(f, "Sample in Buffer,Sample in Window,TRIGGER,accept_event,done,best_bid[31:0],best_ask[31:0],event_detail[139:0]");
                $fdisplay(f, "Radix - UNSIGNED,UNSIGNED,UNSIGNED,HEX,HEX,HEX,HEX,HEX");
                for (i=0; i<2048; i=i+1)
                    $fdisplay(f,"%0d,%0d,%0d,%h,%h,%h,%h,%h",i,i,i==32,samples[i][205],samples[i][204],samples[i][203:172],samples[i][171:140],samples[i][139:0]);
                $fclose(f);
            end
            n=n+1;
        end
    end
endmodule

module tb_capture150;
    reg clk=0, cpu_resetn=0;
    reg [1:0] sw=0;
    wire [7:0] led;
    always #5 clk=~clk;
    capture150_top #(.RELEASE_BITS(7)) dut(.*);

    initial begin
        repeat(2) begin
            cpu_resetn = 0;
            sw = 0;
            repeat (40) @(negedge clk);
            cpu_resetn = 1;
            repeat (2300) @(negedge dut.engine_clk);
            if (led[3:1] !== 3'b001) $fatal(1,"Replay failed at %d",dut.idx);
            sw=1;
            repeat (4) @(negedge dut.engine_clk);
            if (led !== 48) $fatal(1,"Wrong completion count");
            sw=2;
            repeat (4) @(negedge dut.engine_clk);
            if (led !== 9) $fatal(1,"Wrong rejection count");
        end
        $display("PASS: two reset and replay runs, each with 48 completions and 9 expected rejections");
        $finish;
    end
    initial #50000 $fatal(1,"Timeout");
endmodule
