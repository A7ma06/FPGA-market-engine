# Build and test NAS-Eng1ne

Run commands from the repository root. Build outputs stay under `build/`.

## Simulate

Use Python 3.12 and Icarus Verilog 12 with `iverilog` and `vvp` on PATH. On Windows use `py` in place of `python3` if needed.

```sh
python3 verification/check_rtl.py
python3 verification/check_capture.py
python3 verification/check150.py --simulate
python3 -m pip install -r verification/requirements.txt
python3 verification/run.py --depth 16 --mhz 125
```

| Check | What it covers |
|---|---|
| [Directed RTL](../verification/check_rtl.py) | Order updates and errors, 16/64/256-slot replays, reset and clock models from 100 to 150 MHz |
| [150 MHz capture](../verification/check150.py) | Checks the 48 commands against Python and compares all 2,048 samples to the RTL with `--simulate`. Omit that flag for a Python-only check |
| [100 MHz capture](../verification/check_capture.py) | Compares the [original ILA samples](data/ila100/NAS-replay.csv) against a new simulation with the same trigger position |
| [cocotb](../verification/run.py) | Two 10,000-command streams with seed 42. Checks all live orders, both prices, validity and error flags on every response |

The valid stream keeps at most 16 orders live so different depths see the same workload. The run writes `benchmark.csv`, `mixed.csv` and `latency_cycles.csv` under `build/market/`.

Latency runs from acceptance to the edge that publishes the quote. For an ADD, 35 cycles × 1,000 / 125 MHz = **280 ns** in simulation. The ILA samples the registered result one edge later, which explains the 36-sample gap from 32 to 68. The simulated rate includes backpressure. The first and last of 10,000 acceptances span 9,999 intervals, so 9,999 / 0.002449408 s = **4.0822 million updates/s**.

## 150 MHz hardware replay

The [48-command controller](../hw/rtl/replay48.sv) uses the same five engine modules as the six-command demo. The [capture wrapper](../hw/vivado/capture150_top.sv) runs the engine and the ILA from one MMCM output. CPU RESET restarts the replay while the ILA clock keeps running.

1. In a fresh Vivado session choose **Tools → Run Tcl Script** and select [build150.tcl](../hw/vivado/build150.tcl). The project and reports go under `build/run_…/`. Review timing, clock, DRC and routing reports before programming.
2. In **Hardware Manager → Open Target → Auto Connect**, select **Program Device** and use `nas150.bit` and `nas150.ltx` from the same run. Set SW1 and SW0 low.
3. Configure a single 2,048-sample window, trigger position 32 and `accept_event == 1`. Hold CPU RESET, click **Run Trigger**, wait for the analyser to arm, then release reset.
4. With the captured waveform active in that project, run [export150.tcl](../hw/vivado/export150.tcl). Check the exported file with `python3 verification/check150.py path/to/replay.csv --simulate`. Keep all five probes in hexadecimal for export.

| SW1 SW0 | LED readout after a pass |
|---|---|
| 00 | LED0 blinks, LED1 is on, LED2 and LED3 are off |
| 01 | 48 completions, LEDs 5 and 4 |
| 10 | 9 expected rejections, LEDs 3 and 0 |
| 11 | Final command index 47, counting from zero |

| Probe | Contents |
|---|---|
| 0, 1 | Command accepted, response done |
| 2, 3 | Best bid, best ask |
| 4 [139:12] | Complete input word |
| 4 [11:6], [5] | Command index, divided reference clock |
| 4 [4:0] | Fail, pass, ask valid, bid valid, error |

### Clock and sample checks

The [clock report](data/ila150/clocks.rpt) gives a 10.000 ns reference period and a 6.667 ns generated period. The [engine path](data/ila150/engine.rpt) uses this generated clock. The [capture](data/ila150/replay_014837.csv) contains 85 transitions of the reference bit, from sample 9 to 2,025. Each of the 84 intervals spans 24 engine samples and 16 reference periods. That gives **100 MHz × 24 / 16 = 150 MHz** relative to the nominal oscillator. Absolute oscillator accuracy was not measured.

The Python checker extracts only the stimuli from the RTL table and calculates expected orders, quotes and errors independently. The optional Icarus comparison aligns both traces at the trigger. It checks every bit except the phase of the free-running reference divider, whose edge spacing is checked separately. The testbench shortens the reset delay. The first command is accepted at sample 32 and its result is sampled at 68. The last response is at 1,701 and PASS stays high from 1,703 through 2,047.

Vivado reported [zero unconstrained internal endpoints](data/ila150/constraints.rpt), [15 safe clock-crossing endpoints](data/ila150/cdc.rpt) and [zero routing errors](data/ila150/route.rpt). The [four DRC warnings](data/ila150/drc.rpt) include three PDCN-1569 LUT input warnings in the debug hub and one RTSTAT-10 warning covering 25 nets without routable loads. The displayed examples are in the debug hub. The report truncates that list. The [ILA](data/ila150/utilisation.rpt) accounts for all 11 RAMB36 and one RAMB18 block in the capture design.

The waveform and CSV are the original exports. The report headers omit the workstation name and local paths.

## Six-command demo without ILA

In a fresh Vivado session select **Tools → Run Tcl Script** and choose [build.tcl](../hw/vivado/build.tcl). The default build targets the Nexys Video, part `xc7a200tsbg484-1`, at 150 MHz with 16 slots. The script synthesises, places and routes the design. It verifies timed paths at the requested clock and writes a bitstream if setup, hold and pulse width pass.

For a different configuration run one command from a Vivado shell. The sweep stops at the first passing frequency.

```sh
vivado -mode batch -source hw/vivado/build.tcl -tclargs 125 64
vivado -mode batch -source hw/vivado/build.tcl -tclargs sweep 16
```

The clock options are 150, 145, 140, 135, 130, 125 and 100 MHz. The depth options are 16, 64 and 256. Inspect `results.csv` in the printed run directory, then check the clock, constraints, routing and timing reports in its frequency folder. Keep the [simulation clock models](../verification/tb/test_fast.sv) out of synthesis.

The earlier DE0-Nano target uses the [Quartus project](../hw/quartus/market_demo.qpf) and the same RTL. The measurements below apply to the Nexys Video.

### Check the six-command demo

In Hardware Manager select **Open Target → Auto Connect → Program Device**. For the performance build, choose `market.bit` from the passing frequency folder. With SW1 and SW0 low, press and release CPU RESET. LED0 blinks and LED1 indicates pass. LED2 indicates failure. For 16 slots, raising only SW0 should show 35 cycles on LEDs 5, 1 and 0.

## 100 MHz hardware replay

1. Start a fresh Vivado session and run [capture.tcl](../hw/vivado/capture.tcl). This separate 100 MHz build uses five ILA probes and the board clock.
2. Review the reports in `build/basic5_…/`. Program the board with `capture.bit` and the matching `capture.ltx` from that directory.
3. Set `accept_event == 1` and trigger position 32. Hold CPU RESET, click **Run Trigger**, then release CPU RESET.
4. Export all 1,024 samples in hexadecimal. Check the six responses against the replay table below. Read commands on acceptance and quotes on completion.

| Probe | Contents |
|---|---|
| 0, 1 | Command accepted, done |
| 2, 3 | Best bid, best ask |
| 4 [70:69] | 0 ADD, 1 CANCEL, 2 TRADE |
| 4 [68:37], [36:5] | Order ID, quantity |
| 4 [4:0] | Fail, pass, ask valid, bid valid, error |

The final low five bits are `01010`. The replay passed, the bid is valid and the ask is empty. The empty ask displays as `FFFFFFFF`.

[Original 100 MHz waveform](assets/waveform.png) · [ILA CSV](data/ila100/NAS-replay.csv)

| Command | Accepted at sample | Done at sample | Best bid | Best ask |
|---|---:|---:|---:|---:|
| Add bid ID 1, 50 @ 100 | 32 | 68 | 100 | — |
| Add bid ID 2, 20 @ 105 | 69 | 105 | 105 | — |
| Add ask ID 3, 30 @ 110 | 106 | 142 | 105 | 110 |
| Cancel ID 2 | 143 | 165 | 100 | 110 |
| Fill 10 of ID 3 | 166 | 189 | 100 | 110 |
| Fill remaining 20 of ID 3 | 190 | 213 | 100 | — |

Cancelling ID 2 restored the bid to 100. The ask stayed at 110 until the last fill. The board asserted PASS at sample **214**. All 12 fields matched RTL simulation across 1,024 samples, giving **12,288 comparisons with zero mismatches**.

## Timing experiments

| Run | Setup slack | Hold slack |
|---|---:|---:|
| [100 MHz baseline](data/compare100.csv) | +0.526 ns | +0.049 ns |
| [100 MHz candidate](data/compare100.csv) | +1.318 ns | +0.079 ns |
| [Initial sweep at 125 MHz](data/sweep.csv) | +0.416 ns | +0.080 ns |
| [Initial sweep at 150 MHz](data/sweep.csv) | −0.384 ns | +0.106 ns |
| [Revised 150 MHz build](https://github.com/A7ma06/FPGA-market-engine/blob/773469b1ebcf4747b4a2d91edd180af66559b1cc/evidence/routed150/timing.rpt) | +0.354 ns | +0.096 ns |
| [150 MHz after reset and voltage fixes](data/routed150/timing.rpt) | +0.284 ns | +0.037 ns |

The first two rows come from the original 100 MHz comparison. The first sweep is transcribed from the Vivado results screenshot. The six-command 150 MHz build without the ILA improved setup slack by **0.668 ns** against the first 150 MHz run. The sweep establishes a passing target only.

The [order store](../hw/rtl/order_store.sv) uses the search address for IDs and quantities and the scan address for prices and sides. The [setup report](data/routed150/setup.rpt) still shows a quantity read and subtraction on the critical path. The [constraints report](data/routed150/constraints.rpt) shows zero unconstrained internal endpoints. The [XDC](../hw/vivado/nexys_video.xdc) excludes the asynchronous controls and LED outputs from external timing.
