> **Nexys Video branch** · [Vivado frequency sweep, LED checks and 16/64/256-slot simulation results](vivado/README.md)
>
> The original 16-slot DE0-Nano baseline is documented below. Nexys Video timing and hardware tests are pending.

<div align="center">

# FPGA MARKET ENGINE
### From market messages to best bid & offer — in SystemVerilog.

A hardware order-book engine running on the **Terasic DE0-Nano · Cyclone IV E**.  
Decode a **128-bit message**, update a **16-slot order store**, and publish the **best bid and offer** after a complete book scan.

**ADD · CANCEL · TRADE** &nbsp; | &nbsp; **20,000 randomised messages** &nbsp; | &nbsp; **15 directed checks**

[Architecture](#architecture) · [Benchmarks](#simulation-results) · [Hardware capture](#captured-on-silicon) · [Run the tests](#run-the-tests)

</div>

## Architecture

![Parser, order manager, shared store, BBO scan and quote outputs](docs/architecture.svg)

The engine accepts one command at a time on `in_valid && in_ready`. The order manager looks up the order ID and updates the book. The scanner then reads the same 16 slots and publishes the highest bid and lowest ask together. Each side has its own validity flag.

This is a single order book. The engine stores a symbol ID with each order, but the scanner combines all live orders into one quote. Both tests use symbol 1.

## Simulation results

**1.581 million valid updates/s** at a simulated 50 MHz, with **600 ns median** and **720 ns p99** from acceptance to quote. These are RTL results for the core using synthetic traffic. They exclude network and host delays.

![Cumulative quote latency and rolling throughput for the 10,000 valid updates](docs/performance.png)

| Command | Updates | Min cycles | Mean cycles | Median | p95 | p99 | Max |
|:--|--:|--:|--:|--:|--:|--:|--:|
| ADD | 4,114 | 36 | 36.00 | 36 | 36 | 36 | 36 |
| CANCEL | 1,941 | 21 | 25.06 | 24 | 33 | 36 | 36 |
| TRADE | 3,945 | 21 | 25.21 | 24 | 33 | 36 | 36 |
| **All** | **10,000** | **21** | **29.62** | **30** | **36** | **36** | **36** |

**Why 36 cycles?** An ADD remembers the first free slot but still checks the rest of the book for a duplicate ID. A CANCEL or TRADE can stop searching as soon as the ID matches. All three commands then run the full quote scan.

**How throughput is measured.** The next command waits at the input while the engine is busy. Latency ends when `done` rises. The next handshake occurs two cycles later. The benchmark measures 9,999 intervals between 10,000 handshakes over 6,323,500 ns. The graph averages 250 consecutive intervals at a time.

### Verification

The [Python model](verification/order_book.py) uses a dictionary keyed by order ID. It calculates the best prices directly, independently of the hardware search and scan. At every completion the [cocotb test](verification/test_market.py) checks both prices, both validity flags, the error flag and every live order, including its remaining quantity.

| Randomised stream · seed 42 | Messages | Expected rejections | Mismatches |
|:--|--:|--:|--:|
| Mixed commands and error cases | 10,000 | 3,122 | 0 |
| Valid updates used for the benchmark | 10,000 | 0 | 0 |

The mixed test exercises duplicate IDs, a full book, missing orders, zero quantities, oversized trades and a reserved command. Rejected commands must leave the book unchanged. Only the valid stream contributes to the performance figures.

## Board build

| Build footprint | Timing at 50 MHz | Verification |
|:---|:---|:---|
| **3,323 / 22,320 LEs (15%)** | **+5.907 ns setup slack** | **Six-message baseline board replay** |
| **2,651 registers · 19,456 memory bits** | **+0.136 ns hold slack** | **15 integration checks** |

The resource and timing figures cover the **full board demo with SignalTap enabled**. The archived board capture predates the parser optimisation. See [the build comparison below](#inside-the-fpga).

## Captured on silicon

A sell order for 30 hits the book at 110. A trade takes 10. The ask stays at 110. The next trade takes the remaining 20, and the ask disappears. The SignalTap trace below captures the FPGA writing each change into the book.

![Six order-store writes captured on the DE0-Nano](docs/signaltap-order-writes.png)

Read the buses at each rising clock edge where `write_enable` is high. From left to right, the engine adds three orders, cancels the second buy, then writes slot 2 twice. The partial trade keeps the slot valid with 20 units remaining. The final trade clears its valid bit.

## Inside the FPGA

The decoder selects fixed bit ranges combinationally. The order manager latches them on the rising edge where `in_valid && in_ready`. The integration test counts from that edge until `done` rises with the published quote. The first ADD to an empty book took **37 → 36 cycles** in simulation. Cancelling an order in slot 0 took **22 → 21 cycles**. Each saved cycle is 20 ns at the board clock.

| Full board build | [Registered parser](https://github.com/A7ma06/FPGA-market-engine/tree/74900fcd6c8e1348f1166ebcbba1977d9c41bd05) | Combinational parser |
|---|---:|---:|
| Board clock | 50 MHz | 50 MHz |
| Logic elements | 3,338 | 3,323 |
| Dedicated logic registers | 2,668 | 2,651 |
| Embedded memory bits | 19,456 | 19,456 |
| Worst reported setup slack on `CLOCK_50` | +5.352 ns | +5.907 ns |
| Worst reported hold slack on `CLOCK_50` | +0.107 ns | +0.136 ns |

Figures come from the Quartus Prime Lite 25.1 Fitter and Timing Analyzer summaries for the **full board demo with SignalTap enabled**, targeting the Cyclone IV E EP4CE22F17C6. Setup and hold minima are taken separately across the reported timing corners.

## Six messages on hardware

| Replay step | Best bid | Best ask |
|---|---:|---:|
| Add buy at 100, quantity 50 | 100 | — |
| Add buy at 105, quantity 20 | 105 | — |
| Add sell at 110, quantity 30 | 105 | 110 |
| Cancel the buy at 105 | 100 | 110 |
| Trade 10 against the sell | 100 | 110 |
| Trade the final 20 against the sell | 100 | — |

The board controller checks each result. The integration testbench adds **15 passing checks**, including a full book, reuse of slot 15, an oversized trade, backpressure and reset during a pending transaction.

## Run the tests

Install Icarus Verilog with `iverilog` and `vvp` on PATH. Run the following from the repository root. Tested with Python 3.12, cocotb 2.1 and Icarus Verilog 12.

### Randomised verification and benchmark

```sh
python -m pip install -r verification/requirements.txt
python verification/run.py
```

The runner compiles `market_top`, runs both tests and generates the [latency summary](docs/latency_cycles.csv) and plots. Local outputs go to `build/market/` so running the tests leaves the published results untouched.

| Output | Contents |
|:--|:--|
| `mixed.csv`, `benchmark.csv` | Command, error flag, book depth, acceptance time and cycles to quote for each message |
| `latency_cycles.csv` | Latency by command and across the valid stream |
| `performance.png` | Quote latency and rolling throughput |

To regenerate the graphs from the local CSV files, run `python verification/plots.py`. The seed, stream length and clock period are set in [test_market.py](verification/test_market.py).

### Directed SystemVerilog tests

From PowerShell, run

```powershell
.\run_tests.ps1
```

The integration test covers price selection, cancellations, trades, capacity, last-slot reuse, rejected commands, backpressure and reset recovery.

## Replay on hardware

Open quartus/market_demo.qpf in Quartus Prime Lite with Cyclone IV support. Start a full compilation and use the Programmer with USB-Blaster to load output_files/market_board_top.sof. Press and release KEY[0] to replay. LED0 is the heartbeat, LED1 indicates pass, LED2 indicates failure and LED3 indicates the demo is busy.

To capture the writes, open quartus/market_capture.stp. Hold KEY[0], run SignalTap acquisition, then release the button when waiting for the trigger.
