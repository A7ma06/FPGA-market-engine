# Build and test NAS-Eng1ne

Run commands from the repository root. Build outputs stay under `build/`.

## Simulate

Use Python 3.12 and Icarus Verilog 12 with `iverilog` and `vvp` on PATH. On Windows use `py` in place of `python3` if needed.

```sh
python3 verification/check_rtl.py
python3 verification/check_capture.py
python3 -m pip install -r verification/requirements.txt
python3 verification/run.py --depth 16 --mhz 125
```

| Check | What it covers |
|---|---|
| [Directed RTL](../verification/check_rtl.py) | Order updates and errors, 16/64/256-slot replays, reset and clock models from 100 to 150 MHz |
| [Hardware comparison](../verification/check_capture.py) | Compares the [original ILA samples](data/ila100/NAS-replay.csv) against a new simulation with the same trigger position |
| [cocotb](../verification/run.py) | Two 10,000-command streams with seed 42. Checks all live orders, both prices, validity and error flags on every response |

The valid stream keeps at most 16 orders live so different depths see the same workload. The run writes `benchmark.csv`, `mixed.csv` and `latency_cycles.csv` under `build/market/`.

Latency runs from acceptance to the edge that publishes the quote. For an ADD, 35 cycles × 1,000 / 125 MHz = **280 ns** in simulation. The ILA samples the registered result one edge later, which explains the 36-sample gap from 32 to 68. The simulated rate includes backpressure. The first and last of 10,000 acceptances span 9,999 intervals, so 9,999 / 0.002449408 s = **4.0822 million updates/s**.

## Synthesise and implement

In a fresh Vivado session select **Tools → Run Tcl Script** and choose [build.tcl](../hw/vivado/build.tcl). The default build targets the Nexys Video, part `xc7a200tsbg484-1`, at 150 MHz with 16 slots. The script synthesises, places and routes the design. It verifies timed paths at the requested clock and writes a bitstream if setup, hold and pulse width pass.

For a different configuration run one command from a Vivado shell. The sweep stops at the first passing frequency.

```sh
vivado -mode batch -source hw/vivado/build.tcl -tclargs 125 64
vivado -mode batch -source hw/vivado/build.tcl -tclargs sweep 16
```

The clock options are 150, 145, 140, 135, 130, 125 and 100 MHz. The depth options are 16, 64 and 256. Inspect `results.csv` in the printed run directory, then check the clock, constraints, routing and timing reports in its frequency folder. Keep the [simulation clock models](../verification/tb/test_fast.sv) out of synthesis.

The earlier DE0-Nano target uses the [Quartus project](../hw/quartus/market_demo.qpf) and the same RTL. The measurements below apply to the Nexys Video.

## Test on the FPGA

In Hardware Manager select **Open Target → Auto Connect → Program Device**. For the performance build, choose `market.bit` from the passing frequency folder. With SW1 and SW0 low, press and release CPU RESET. LED0 blinks and LED1 indicates pass. LED2 indicates failure. For 16 slots, raising only SW0 should show 35 cycles on LEDs 5, 1 and 0.

### Capture the replay

1. Start a fresh Vivado session and run [capture.tcl](../hw/vivado/capture.tcl). This separate 100 MHz build uses five ILA probes and the board clock.
2. Review the reports in `build/basic5_…/`. Program the board with `capture.bit` and the matching `capture.ltx` from that directory.
3. Set `accept_event == 1` and trigger position 32. Hold CPU RESET, click **Run Trigger**, then release CPU RESET.
4. Export all 1,024 samples in hexadecimal. Check the six responses against the [replay table](../README.md#hardware-replay-at-100-mhz). Read commands on acceptance and quotes on completion.

| Probe | Contents |
|---|---|
| 0, 1 | Command accepted, done |
| 2, 3 | Best bid, best ask |
| 4 [70:69] | 0 ADD, 1 CANCEL, 2 TRADE |
| 4 [68:37], [36:5] | Order ID, quantity |
| 4 [4:0] | Fail, pass, ask valid, bid valid, error |

The final low five bits are `01010`. The replay passed, the bid is valid and the ask is empty. The empty ask displays as `FFFFFFFF`.

## Timing experiments

| Run | Setup slack | Hold slack |
|---|---:|---:|
| [100 MHz baseline](data/compare100.csv) | +0.526 ns | +0.049 ns |
| [100 MHz candidate](data/compare100.csv) | +1.318 ns | +0.079 ns |
| [Initial sweep at 125 MHz](data/sweep.csv) | +0.416 ns | +0.080 ns |
| [Initial sweep at 150 MHz](data/sweep.csv) | −0.384 ns | +0.106 ns |
| [Revised 150 MHz build](https://github.com/A7ma06/FPGA-market-engine/blob/773469b1ebcf4747b4a2d91edd180af66559b1cc/evidence/routed150/timing.rpt) | +0.354 ns | +0.096 ns |
| [150 MHz after reset and voltage fixes](data/routed150/timing.rpt) | +0.284 ns | +0.037 ns |

The first two rows come from the original 100 MHz comparison. The first sweep is transcribed from the Vivado results screenshot. The final 150 MHz build improved setup slack by **0.668 ns** against the first 150 MHz run. The sweep establishes a passing target only.

The [order store](../hw/rtl/order_store.sv) uses the search address for IDs and quantities and the scan address for prices and sides. The [setup report](data/routed150/setup.rpt) still shows a quantity read and subtraction on the critical path. The [constraints report](data/routed150/constraints.rpt) shows zero unconstrained internal endpoints. The [XDC](../hw/vivado/nexys_video.xdc) excludes the asynchronous controls and LED outputs from external timing.
