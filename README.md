# NAS-Eng1ne

A 16-slot, single-symbol order book in SystemVerilog. The Nexys Video ran **48 commands at 150 MHz**. Every response matched the Python reference book.

[RTL](hw/rtl) · [Reproduce the capture](docs/build.md#150-mhz-hardware-replay) · [Hardware data](docs/data/ila150) · [Verification](verification)

## System architecture

![The planned Nasdaq ITCH feed and paper order path appear above the 150 MHz hardware replay in red.](docs/assets/architecture.svg)

**On the FPGA** · The [replay controller](hw/rtl/replay48.sv) sends one custom 128-bit command at a time. The [manager](hw/rtl/order_manager.sv) updates the [order store](hw/rtl/order_store.sv). The [scanner](hw/rtl/bbo_engine.sv) finds the highest bid and lowest ask. The controller checks both prices, their validity flags and the error response before sending the next command.

**Planned** · Receive [Nasdaq TotalView-ITCH 5.0](https://www.nasdaqtrader.com/content/technicalsupport/specifications/dataproducts/NQTVITCHSpecification_5.0.pdf) over 1 GbE, unpack MoldUDP64 and decode the ITCH messages. The indexed book will support 64-bit order references, partial cancels and replacements. The 10 GbE stage targets a future board with SFP+.

## Hardware replay at 150 MHz

![Original Nexys Video ILA capture showing 48 commands and the final bid of 0x6C and ask of 0x72](docs/assets/ila150.png)

[Original ILA CSV](docs/data/ila150/replay_014837.csv) · [Replay checker](verification/check150.py) · [Engine timing path](docs/data/ila150/engine.rpt)

The FPGA completed **39 updates and 9 expected rejections**. The last response arrived at sample 1,701 with a bid of **108** and an ask of **114**. The board asserted PASS at sample 1,703. All 2,048 samples matched RTL simulation on the command, quote and status signals. The [clock check](docs/build.md#clock-and-sample-checks) measured a 3:2 ratio to the board’s 100 MHz reference.

| Commands | What the replay checks |
|---|---|
| 1–7 | Improve the bid, cancel it, fill the ask in two trades and empty the book |
| 8–23 | Reject missing IDs, duplicates, zero sizes, overfills and an invalid opcode. Preserve tied bids |
| 24–39 | Fill all 16 slots with alternating bids and asks |
| 40–48 | Reject overflow, reuse the last slot and recover the next best price |

## Implementation · Artix-7 XC7A200T-1

| Vivado 2026.1 build | Setup slack | Hold slack | Pulse width slack | Fully routed nets |
|---|---:|---:|---:|---:|
| [150 MHz · 48 commands with ILA](docs/data/ila150/timing.rpt) | +0.432 ns | +0.054 ns | +2.083 ns | [4,806 / 4,806](docs/data/ila150/route.rpt) |
| [150 MHz · six commands without ILA](docs/data/routed150/timing.rpt) | +0.284 ns | +0.037 ns | +2.083 ns | [432 / 432](docs/data/routed150/route.rpt) |
| [100 MHz · six commands with ILA](docs/data/ila100/timing.rpt) | +3.142 ns | +0.050 ns | +3.750 ns | [3,956 / 3,956](docs/data/ila100/route.rpt) |

In the [48-command build](docs/data/ila150/utilisation.rpt), the engine used **212 LUTs, 103 flip-flops, zero BRAM and zero DSP blocks**. The complete design used 1,966 LUTs and 3,507 flip-flops including the replay, ILA and debug hub. The [DRC report](docs/data/ila150/drc.rpt) lists four warnings, detailed in the [build notes](docs/build.md#clock-and-sample-checks).

## Simulation

The [cocotb regression](verification/test_market.py) checked 20,000 commands against a [Python order book](verification/order_book.py). The mixed stream included 3,122 expected rejections. The 10,000 valid updates took **29 cycles at p50** and **35 cycles at p99**, averaging **4.082 million updates/s** with a simulated 125 MHz clock.

[Run the tests](docs/build.md#simulate) · [Timing experiments](docs/build.md#timing-experiments) · [Earlier 100 MHz capture](docs/build.md#100-mhz-hardware-replay)
