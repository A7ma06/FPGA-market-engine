# NAS-Eng1ne  /  V2

A single-symbol FPGA order book that processes ADD, CANCEL and TRADE messages and publishes the best bid and offer. The Nexys Video demo replays six commands and checks each result in hardware.

**100 MHz hardware replay**  ·  **150 MHz routed timing**  ·  **16 slots**  ·  **20,000 simulated commands**

![Waveform plotted from the Nexys Video hardware capture](docs/hardware.png)

The Nexys Video accepted six commands and passed its on-board checks. All 12 recorded fields matched a fresh RTL simulation on every one of the 1,024 samples, including the 32 samples before the trigger. That gives **12,288 field comparisons with zero mismatches** for this fixed replay.

[Raw ILA export](evidence/ila100/NAS-replay.csv) · [Original Vivado screenshot](evidence/ila100/waveform.png) · [Reproduce the comparison](evidence/ila100/README.md) · [Earlier DE0-Nano implementation](https://github.com/A7ma06/FPGA-market-engine/tree/8da0b6d7a0a8bc10cd75afe9578decf2c8db2df7)

## System architecture

![Current and planned system architecture](docs/architecture.png)

[Build the 150 MHz recheck](recheck/README.md) · [Earlier sweep and tests](BUILD.md) · [Capture on hardware](docs/capture.md) · [Network and 10 GbE roadmap](docs/roadmap.md)

## Routed implementation

![Critical path by slice](docs/critical-path.png)

The latest 150 MHz run passed with **+0.284 ns setup** and **+0.037 ns hold** slack. The board demo used 272 LUTs and 185 flip-flops. All 432 routable nets were routed. Both earlier warnings cleared. Physical replay at this frequency remains to be checked.

[Latest Vivado evidence and placement](evidence/recheck150/README.md) · [Previous 150 MHz implementation](evidence/routed150/README.md)

## What changed

The original design selected one memory address for both searching and scanning. The 100 MHz timing report showed that selector on the slowest path. The search counter now drives ID and quantity reads directly, while the scan counter drives side and price. Only the valid bits need both addresses. The scanner also initialises as the manager finishes, saving one cycle on every tested command.

| Vivado run on XC7A200T-1 | Target | Setup slack | Hold slack | Result |
|---|---:|---:|---:|---|
| Experiment 01 | 125 MHz | +0.416 ns | +0.080 ns | Pass |
| Experiment 01 | 150 MHz | −0.384 ns | +0.106 ns | Fail |
| Experiment 02 | 150 MHz | +0.354 ns | +0.096 ns | Pass |
| Reset and voltage recheck | 150 MHz | +0.284 ns | +0.037 ns | Pass |

The 150 MHz runs used the same target and book depth. Setup slack improved by 0.738 ns from Experiment 01 to 02. The subsequent recheck cleared two warnings and retained a 0.668 ns improvement over Experiment 01. Pulse-width slack was +2.083 ns in all three 150 MHz runs. Experiment 01 values come from the sweep summary. The Experiment 02 values were checked against the full timing report. The sweep ended at the first pass. Maximum frequency and a physical 150 MHz replay remain unverified.

## Compare the RTL simulation

![Six-message simulation trace](docs/replay.png)

The second buy improves the bid from 100 to 105. Cancelling that order restores 100. A trade of 10 leaves 20 at the ask of 110. The final trade removes that ask. An invalid side is drawn as a dash.

[Raw replay samples](evidence/replay.csv) · [Replay controller](rtl/market_demo_controller.sv) · [Order store](rtl/order_store.sv)

The diagram above numbers the first acceptance as sample 0. The ILA trigger was at buffer sample 32, and the first done was sampled at 68. The RTL publishes the first ADD result just after edge 35, counting the acceptance edge as zero. A rising-edge analyser sees the updated done flag at sample 36. At 150 MHz the 35-cycle interval corresponds to **233.3 ns** of core latency. This calculation excludes transport and host processing.

## Verification

Run from the repository root with Python 3 and Icarus Verilog installed.

```sh
python3 verification/check_capture.py
sh verification/check_rtl.sh
python3 -m pip install -r verification/requirements.txt
python3 verification/run.py --depth 16 --mhz 125
```

The Python model checks each live order, quote, side-valid flag and error response. Both seeded streams passed. The mixed stream included 3,122 expected rejections. In the valid-only stream, median latency fell from 30 to 29 cycles and p99 from 36 to 35 cycles. The graph below uses an ideal **125 MHz simulation clock**.

![Valid stream simulation](evidence/performance.png)

[Directed tests](evidence/directed.txt) · [Comparison](evidence/comparison.txt) · [Simulation log](evidence/simulation.txt) · [Latency data](evidence/latency_cycles.csv)

The current design accepts one command at a time. The demo uses a fixed sequence, so synthesis can simplify logic. The next milestone is deterministic Rust replay over 1 GbE with an independent host check. The later ITCH and 10 GbE stages are described in the roadmap.
