# Nexys Video builds

Use a fresh Vivado session for each run. The tested device is XC7A200T-1SBG484C. Set SW1 and SW0 low for status. LED0 blinks, LED1 indicates pass and LED2 indicates failure.

| Purpose | Script from repository root | Evidence |
|---|---|---|
| Capture the six-command replay with five ILA probes at 100 MHz | [vivado/capture_basic.tcl](capture_basic.tcl) | [Hardware capture and comparison](../evidence/ila100/README.md) |
| Route the final 16-slot demo at 150 MHz without an ILA | [recheck/verify_150.tcl](../recheck/verify_150.tcl) | [Final implementation reports](../evidence/recheck150/README.md) |
| Reproduce the earlier 125–150 MHz sweep and original warnings | [vivado/fine_sweep.tcl](fine_sweep.tcl) | [Experiment 02](../evidence/routed150/README.md) |
| Build the direct 100 MHz demo at 16, 64 or 256 slots | [vivado/build.tcl](build.tcl) | [Depth simulations](../evidence/directed.txt) |

For the direct build run `vivado -mode batch -source vivado/build.tcl -tclargs 16` in the Vivado command shell. The first ADD takes 2 × depth + 3 cycles. With only SW0 high the LEDs show the low byte. With only SW1 high they show the high byte.

| Slots | High byte | Low byte | Simulated cycles |
|---|---|---|---|
| 16 | 0x00 | 0x23 | 35 |
| 64 | 0x00 | 0x83 | 131 |
| 256 | 0x02 | 0x03 | 515 |

[Capture instructions](../docs/capture.md) · [Earlier measurements](https://github.com/A7ma06/FPGA-market-engine/blob/8da0b6d7a0a8bc10cd75afe9578decf2c8db2df7/vivado/README.md)
