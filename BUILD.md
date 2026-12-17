# NAS-Eng1ne V2 · Experiment 02

**16 slots · Nexys Video · XC7A200T-1 · SystemVerilog**

Experiment 01 met routed timing at 125 MHz with +0.416 ns setup and +0.080 ns hold slack. At 150 MHz setup slack was −0.384 ns. This version saves one cycle per command in simulation and tests smaller clock steps. The 150 MHz run passed routed timing. Its board replay is pending.

## Build in Vivado

1. Extract the ZIP to a new folder. Keep the Experiment 01 folder and its 125 MHz bitstream.
2. Open a fresh Vivado session with no project open. Select **Tools → Run Tcl Script** and choose **vivado/fine_sweep.tcl** inside this folder.
3. The script runs 150, 145, 140, 135, 130 and 125 MHz in descending order. It closes each in-memory project and stops at the first passing build. You can watch the Tcl Console and open **build/fine_YYYYMMDD_HHMMSS/results.csv** to see progress. FAIL means a negative slack. ERROR means that a build or report check failed.
4. Check the passing folder's timing.rpt, clocks.rpt and route.rpt for the intended clock, constrained internal paths, clean routing and non-negative setup, hold and pulse-width slack. Inspect top10.rpt for the slowest paths and utilisation.rpt for resource costs. Save the reports and results.csv. If nothing passes, keep the previous 125 MHz build.
5. To test the passing build, open Hardware Manager → Open Target → Auto Connect. Select the XC7A200T, click **Program Device** and select **market.bit** from the passing MHz folder. This script does not program the board automatically.

For one specific target, from the extracted root in a Vivado command shell run `vivado -mode batch -source vivado/fine_sweep.tcl -tclargs 125`. Use this to compare both versions at the same frequency. The sweep finds the first pass among its tested frequencies. It cannot establish an absolute maximum.

## Check the board

Set both switches low, press and release CPU RESET, then check these views after replay.

| SW1 | SW0 | Expected LEDs |
|---|---|---|
| 0 | 0 | LED0 blinks, LED1 stays on for pass, LED2 and LED3 stay off |
| 0 | 1 | LED5, LED1 and LED0 on for 35 cycles (0x23) |
| 1 | 0 | All off because the upper byte is zero |

The old build displays 36 (0x24) in the low byte. For the new build, the first ADD takes 35 × 1000 / MHz ns from acceptance to quote. That would be 280 ns at 125 MHz or 250 ns at 140 MHz if timing closes and the cycle count is verified.

## RTL changes

- The manager's DONE cycle starts the best bid and offer scan. The first slot is sampled on the following cycle. This removes the extra SCAN_START state.
- The previous 100 MHz routed report showed the shared address selector feeding the order ID comparison and the best bid path. The search counter now addresses IDs and quantities directly. The scanner addresses prices and sides directly. Both read validity. Only ADD writes the immutable order fields. CANCEL invalidates the slot and clears its unused quantity. A partial TRADE updates quantity while preserving the original order fields.
- The clock wrapper uses the 100 MHz board input and an MMCM. The 125 and 150 MHz ratios are unchanged. The added targets use a divide-by-five input and a divide-by-eight output.

The three original files are in **reference/**. The patches in **evidence/** show each change. The Vivado script reads only the active design files. The fixed board replay allows synthesis to simplify some paths. Its timing and utilisation describe that demo.

## Verification

Both seeded streams passed against the Python reference at every transaction. The 10,000 mixed commands included 3,122 expected rejections. The 10,000 valid updates averaged 28.62 cycles to quote, with a median of 29 and p99 of 35. All 20,000 commands took exactly one fewer cycle than Experiment 01.

![16-slot RTL simulation with an ideal 125 MHz clock](evidence/performance.png)

The simulated rate of 4.082 million valid updates/s uses consecutive acceptance intervals including backpressure. This excludes network transport. The plot and CSVs use an ideal 125 MHz simulation clock. The clock model checks ratios, reset sequencing and replay only. Physical timing requires Vivado.

With Icarus Verilog and Python 3.12 on PATH, run from this folder in a shell with sh available.

```sh
python3 -m pip install -r verification/requirements.txt
python3 verification/run.py --depth 16 --mhz 125
sh verification/check_rtl.sh
```

The Python run writes CSVs and a plot to build/market. The shell checks the core, depth variants, board replay and clock model. Keep verification/test_fast.sv out of synthesis because it contains simulation stand-ins for the clock primitives.
