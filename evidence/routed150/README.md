# Experiment 02 · Routed 150 MHz demo

Vivado 2026.1, 16 December 2026. The design is fast_top on XC7A200T-1 with 16 slots, a fixed six-command replay and LED outputs. These ten reports came from the routed checkpoint. Computer names and local directories were removed from the report headers. The report data is unchanged. [Export index](index.txt)

![Timing comparison and path delay](../../docs/timing.png)

## Timing and coverage

| Check | Finding |
|---|---|
| [Generated clock](clocks.rpt) | faster.clk_out, 6.667 ns, generated from sys_clk |
| [Timing](timing.rpt) | Setup +0.354 ns, hold +0.096 ns, pulse width +2.083 ns. Zero failures across 828 setup, 828 hold and 253 pulse-width checks |
| [Setup](setup.rpt) | search_addr_reg[2] to quantity memory, 9 logic levels, including 6 CARRY4 cells. Of the 5.771 ns data delay, logic accounts for 2.604 ns and routing for 3.167 ns |
| [Hold](hold.rpt) | price_q_reg[3] to price memory, 0.257 ns data delay |
| [Routing](route.rpt) | All 431 routable nets fully routed, zero routing errors |
| [Constraints](constraints.rpt) | Zero unconstrained internal endpoints. Three input exceptions cover CPU RESET and the two switches. Eight output exceptions cover LEDs |
| [Clock crossings](cdc.rpt) | Three reported safe endpoints, zero unsafe or unknown. The separate reset warning below still applies |
| [Utilisation](utilisation.rpt) | Demo total 273 LUTs including 32 LUTRAMs, 185 flip-flops, no BRAM or DSP. The engine inside this demo accounts for 230 LUTs and 95 flip-flops |

The slowest setup path reads the current quantity and passes through the arithmetic chain back to quantity memory. The delay figures describe the data path only. Clock skew, uncertainty and setup time also affect slack. A fixed replay allows logic simplification, so the resource counts and timing apply to this implementation. The 150 MHz clock target is the highest tested passing frequency in this sweep. The board replay and sustained external throughput remain unverified.

## Two warnings resolved in the [later run](../recheck150/README.md)

- [LUTAR-1](methodology.rpt) flags the LUT combining the reset button and MMCM lock before the reset synchroniser. A glitch could reset the demo unexpectedly. The report identifies a risk. It does not record a glitch occurring.
- [CFGBVS-1](drc.rpt) flags the missing configuration bank voltage properties. Vivado cannot fully check compatibility without them.

The [separate recheck](../../recheck/README.md) addresses these warnings for a new implementation. The measurements above apply to the original checkpoint.

## Device placement

| Full device | Placement detail |
|---|---|
| ![Device view](../../docs/device.png) | ![Placement detail](../../docs/placement.png) |

These screenshots show the selected region of the design. The named path and timing margin come from the setup report.
