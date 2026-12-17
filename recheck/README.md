# Independent 150 MHz recheck

The [new run](../evidence/recheck150/README.md) passed at 150 MHz and cleared both warnings from the [routed demo](../evidence/routed150/README.md). The measured wrapper and XDC stay in vivado/. Both builds use the same RTL in rtl/. Keep both top files out of the same file set.

## Run

1. Extract the entire archive. Open a fresh Vivado session with no project open.
2. Select **Tools → Run Tcl Script → recheck/verify_150.tcl**. The script targets only 150 MHz and leaves the routed design open.
3. Inspect **build/recheck_.../results.csv** and the ten reports in that folder. Save the Timing Summary screenshot. Select the slowest setup path in the Paths tab and open the schematic. The new worst path may differ from the original.
4. Verify that CFGBVS-1 and LUTAR-1 cleared, with no new concerns in the design rule, methodology, CDC and constraint reports. Confirm the 6.667 ns clock, full routing, no unconstrained internal endpoints and nonnegative timing slacks. A CSV pass only covers timing. If checks fail, keep the reports for diagnosis.
5. After review, programme the matching market.bit. Test power-up, reset during replay and repeated resets. Expect LED1 on, LED2 off and LED0 blinking with both switches low. SW0 alone should display 0x23. The separate 100 MHz ILA flow is documented in [capture.md](../docs/capture.md).

## Scope

The recheck uses the [Digilent Nexys Video master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-Video-Master.xdc) settings for configuration bank 0. In MMCM mode CPU RESET resets the MMCM directly. LOCKED alone feeds the board reset synchroniser, removing the two-input gate on its asynchronous preset. The existing two flip-flops release reset on the engine clock. In direct mode the button drives the synchroniser. After clock loss, assert CPU RESET to reset the MMCM. See [AMD MMCME2_BASE](https://docs.amd.com/r/en-US/ug953-vivado-7series-libraries/MMCME2_BASE).

The [simulation log](replay_test.txt) covers two replays at each clock setting using a behavioural clock model. The recheck ran in Vivado 2026.1. Physical reset and replay checks are pending. No timing exceptions were added.
