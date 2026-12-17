# Six-command replay on the Nexys Video

Vivado hardware capture, 17 December 2026 · 100 MHz debug build · 1,024 samples · trigger on accept_event at position 32.

![Unmodified Vivado waveform](waveform.png)

## Read the trace

The six done pulses show that the engine returned six results. The improved bid is 0x69 (105) and the sell order sets the ask to 0x6E (110). Cancelling the better buy restores the bid to 0x64 (100). The ask stays at 110 after the partial fill and becomes invalid after the last trade.

Read the final interval on the right, since the left-hand value column follows the cursor. The low five bits of event_detail are 01010, ordered as fail, pass, ask valid, bid valid and error. The pass bit is high. The engine has a valid bid and no valid ask. The displayed FFFFFFFF is the empty ask value.

The [on-board checker](../../rtl/market_demo_controller.sv) enters PASS only after all six results match the expected quotes without an error. The screenshot documents the self-test outcome. The [raw export](NAS-replay.csv) matched the RTL simulation for every recorded field on every sample. The debug clock is independent of the 150 MHz implementation result.

## Cycle-by-cycle comparison

Run `python3 verification/check_capture.py` from the repository root with Icarus Verilog on PATH. The [checker](../../verification/check_capture.py) decodes the 71-bit event bus and compares all twelve fields against a fresh [board simulation](../../verification/ila_window.sv). The simulation models the same reset release and first acceptance at sample 32. No per-event realignment is used. The raw capture remains unchanged.

| Command | Accepted | Done | Best bid | Best ask |
|---|---:|---:|---:|---:|
| ADD buy 1 | 32 | 68 | 100 | — |
| ADD buy 2 | 69 | 105 | 105 | — |
| ADD sell 3 | 106 | 142 | 105 | 110 |
| CANCEL 2 | 143 | 165 | 100 | 110 |
| TRADE 3 × 10 | 166 | 189 | 100 | 110 |
| TRADE 3 × 20 | 190 | 213 | 100 | — |

PASS first appears at sample 214 and stays asserted through sample 1023. Error and fail remain low. The [result](comparison.txt) covers a single deterministic replay. The 20,000-command regression is a separate simulation.

Run `python3 verification/plot_capture.py` with matplotlib installed to recreate the [hardware chart](../../docs/hardware.png).

## Debug build

- [Timing](timing.rpt) shows +3.142 ns setup and +0.050 ns hold slack.
- [Routing](route.rpt) shows 3,956 of 3,956 routable nets fully routed and zero routing errors.
- [Instrumented wrapper](trace_top.sv.txt) shows the five probe connections. [Signal map](../../docs/capture.md#five-ila-ports)
- [SHA-256 fingerprints](SHA256SUMS) identify the original bitstream and probe metadata. Local paths and host names were removed from report headers.

With the captured waveform active, export from the Vivado Tcl Console using the following command.

```tcl
write_hw_ila_data -csv_file [file join $::env(USERPROFILE) Downloads NAS-replay.csv] [current_hw_ila_data]
```
