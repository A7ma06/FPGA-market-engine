# NAS-Eng1ne

A SystemVerilog order book for the **Nexys Video**. It processes one ADD, CANCEL or TRADE at a time and publishes the best bid and offer for a single symbol.

[RTL](hw/rtl) · [Build and test](docs/build.md) · [Hardware data](docs/data) · [Verification](verification)

## System architecture

![The planned Nasdaq ITCH feed, indexed book and paper order path appear above the separate V2 hardware replay in red.](docs/assets/architecture.svg)

**V2 on the FPGA** · The [replay controller](hw/rtl/market_demo_controller.sv) sends six local commands in a custom 128-bit format. The [manager](hw/rtl/order_manager.sv) updates the [16-slot store](hw/rtl/order_store.sv), then the [scanner](hw/rtl/bbo_engine.sv) finds the highest bid and lowest ask. The controller checks each response before sending the next command.

**Planned feed** · Nasdaq [TotalView-ITCH 5.0](https://www.nasdaqtrader.com/content/technicalsupport/specifications/dataproducts/NQTVITCHSpecification_5.0.pdf) messages arrive inside MoldUDP64 packets on the UDP feed. The receiver will unpack the messages and decode them into book updates. The planned book will handle 64-bit order references, partial cancels and replacements. The first Ethernet target is 1 GbE on the Nexys Video, with 10 GbE on a future SFP+ board.

## Hardware replay at 100 MHz

![Original Vivado ILA capture of the six-command replay on the Nexys Video](docs/assets/waveform.png)

[Original ILA CSV](docs/data/ila100/NAS-replay.csv) · [Probe map](docs/build.md#capture-the-replay) · [Compare against RTL](verification/check_capture.py)

| Command | Accepted at sample | Done at sample | Best bid | Best ask |
|---|---:|---:|---:|---:|
| Add bid ID 1, 50 @ 100 | 32 | 68 | 100 | — |
| Add bid ID 2, 20 @ 105 | 69 | 105 | 105 | — |
| Add ask ID 3, 30 @ 110 | 106 | 142 | 105 | 110 |
| Cancel ID 2 | 143 | 165 | 100 | 110 |
| Fill 10 of ID 3 | 166 | 189 | 100 | 110 |
| Fill remaining 20 of ID 3 | 190 | 213 | 100 | — |

Cancelling ID 2 restored the bid to 100. The ask stayed at 110 until the last fill. The board asserted PASS at sample **214**. All 12 fields matched RTL simulation across 1,024 samples, giving **12,288 comparisons with zero mismatches**.

## Implementation · Artix-7 XC7A200T-1

| Vivado 2026.1 build | Setup slack | Hold slack | Pulse width slack | Fully routed nets |
|---|---:|---:|---:|---:|
| [100 MHz · ILA capture](docs/data/ila100/timing.rpt) | +3.142 ns | +0.050 ns | +3.750 ns | [3,956 / 3,956](docs/data/ila100/route.rpt) |
| [150 MHz · post-route](docs/data/routed150/timing.rpt) | +0.284 ns | +0.037 ns | +2.083 ns | [432 / 432](docs/data/routed150/route.rpt) |

After separating the search and scan addresses, setup slack at 150 MHz improved from [−0.384 ns](docs/data/sweep.csv) to [+0.284 ns](docs/data/routed150/results.csv). Starting the scan as the update finishes saved one cycle per command.

The [150 MHz demo](docs/data/routed150/utilisation.rpt) used **272 LUTs, 185 flip-flops, 0 BRAMs and 0 DSPs**. These figures cover the fixed replay without the ILA. A 150 MHz board capture is still pending.

## Verification

The [cocotb tests](verification/test_market.py) checked 20,000 commands against a [Python order book](verification/order_book.py). The mixed stream included 3,122 expected rejections. The 10,000 valid updates took **29 cycles at p50** and **35 cycles at p99**, averaging **4.082 million updates/s** with a simulated 125 MHz clock.

[Reproduce the results](docs/build.md#simulate) · [Timing experiments](docs/build.md#timing-experiments) · [Vivado reports](docs/data/routed150)
