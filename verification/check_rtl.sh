#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
iverilog -g2012 -s tb_market_top -o build/tb rtl/*.sv tb/tb_market_top.sv
vvp build/tb
for d in 16 64 256; do
    for top in tb_depth tb_nexys; do
        iverilog -g2012 -s "$top" -P"$top".DEPTH=$d -o "build/$top" rtl/*.sv "tb/$top.sv"
        vvp "build/$top"
    done
done
for m in 125 130 135 140 145 150; do
    iverilog -g2012 -s test_fast -Ptest_fast.MHZ=$m -o build/fast rtl/*.sv vivado/fast_top.sv verification/test_fast.sv
    vvp build/fast
done
