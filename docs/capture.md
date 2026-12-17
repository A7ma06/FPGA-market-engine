# Capture the replay on the Nexys Video

## 1 · Preserve the 150 MHz result

Use the existing build/recheck_20261216_234845 folder. Save results.csv, timing.rpt, clocks.rpt, utilisation.rpt, route.rpt and setup.rpt. Check routing, the generated clock and unconstrained internal endpoints. Keep the checkpoint and bitstream locally.

In Vivado choose Open Checkpoint and select the recheck folder’s routed.dcp. Capture the Design Timing Summary with the clock and slack values legible. For a second image select the engine hierarchy in Netlist and open Schematic with F4. Keep the parser, manager and BBO visible if preserved. A flattened netlist can obscure the module structure. Use the architecture diagram as the overview.

Program that folder's market.bit in Hardware Manager. With SW1 and SW0 low, press and release CPU RESET. LED0 should blink, LED1 should remain on and LED2 should stay off. Set only SW0 high. Photograph LED5, LED1 and LED0 lit (35). Return both switches low. Keep this evidence separate from the following debug build.

## 2 · Record a hardware trace

The original bitstream contains no ILA. Use a fresh Vivado session and select **Tools → Run Tcl Script → vivado/capture_basic.tcl** from this package. This creates a separate 100 MHz project using the board clock and adds a 1,024-sample ILA to a generated copy of the board wrapper. The debug build can change timing and resource usage. The [captured hardware waveform](../evidence/ila100/README.md) shows the replay pass on the Nexys Video.

1. Find the new build/basic5_... folder. Check timing.rpt and route.rpt. Use the matching capture.bit and capture.ltx in Hardware Manager → Open Target → Auto Connect → Program Device.
2. In the ILA dashboard, set probe0 equal to 1 as the trigger, with trigger position 32. Set probe2 and probe3 to unsigned decimal. Expand probe4 for flags.
3. Hold CPU RESET, click Run Trigger, then release CPU RESET. This build keeps the analyser clock running through reset. Zoom to the first 200 samples after the trigger.
4. Check six pulses on probe1. On probe4, bits 0 and 4 should stay low. Bit 3 should go high after the final response. Check prices only when the corresponding side is valid.
5. Save a screenshot showing the probe names, price values and final pass. Export the ILA samples to CSV and retain the timing report from this same build. Label the trace 100 MHz debug. Reprogram the 150 MHz bitstream to return to the performance build.

### Five ILA ports

The [Vivado 2026.1 Basic tier](https://docs.amd.com/r/2026.1-English/ug973-vivado-release-notes-install-license/Feature-Availability-by-Subscription-Tier) supports five instantiated ILA probes. The widest port here is 71 bits. The ILA captures 1,024 samples at 100 MHz. All twelve original fields remain visible.

| Probe | Signal |
|---|---|
| 0 | Command accepted, trigger on 1 |
| 1 | Done |
| 2 | Best bid, unsigned 32-bit |
| 3 | Best ask, unsigned 32-bit |
| 4 bit 0 | Error |
| 4 bit 1 | Bid valid |
| 4 bit 2 | Ask valid |
| 4 bit 3 | Replay pass |
| 4 bit 4 | Replay fail |
| 4 bits 36–5 | Quantity |
| 4 bits 68–37 | Order ID |
| 4 bits 70–69 | Command type (0 ADD, 1 CANCEL, 2 TRADE) |

Read the command fields at acceptance. Read the quote and its validity at done. At completion the low five bits of probe4 should be 02, 02, 06, 06, 06, 02 in hex across the six responses. The next sample shows 0A as pass goes high. The invalid ask can show 4294967295 in unsigned decimal.

| Command | Expected bid | Expected ask | Done sample relative to first acceptance |
|---|---:|---:|---:|
| ADD buy 1 | 100 | — | 36 |
| ADD buy 2 | 105 | — | 73 |
| ADD sell 3 | 105 | 110 | 110 |
| CANCEL 2 | 100 | 110 | 133 |
| TRADE 3 × 10 | 100 | 110 | 157 |
| TRADE 3 × 20 | 100 | — | 181 |

## Reproduce the reference waveform

Run from the project root with Icarus Verilog and the Python dependencies installed.

```sh
mkdir -p build
iverilog -g2012 -s replay_trace -o build/trace rtl/*.sv verification/replay_trace.sv
vvp build/trace > evidence/replay.csv
python3 verification/figures.py
```
