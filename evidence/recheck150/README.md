# V2 · Final 150 MHz routing check

16 December 2026 · Vivado 2026.1 · XC7A200T-1 · fast_top · 16 slots

The design met all specified timing constraints. The earlier configuration voltage and reset warnings cleared. The bitstream still needs an on-board replay check. This demo uses a fixed six-command sequence, so the synthesis tool can simplify the logic.

| Check | Result |
|---|---|
| [Clock](clocks.rpt) | R4 input at 100 MHz. The MMCM produces faster.clk_out at 150 MHz (6.667 ns). |
| [Timing](timing.rpt) / [CSV](results.csv) | Setup +0.284 ns, hold +0.037 ns, pulse width +2.083 ns. No failing endpoints. |
| [Routing](route.rpt) | All 432 routable nets fully routed, zero errors. |
| [Utilisation](utilisation.rpt) | Board demo 272 LUTs and 185 FFs, including 229 LUTs and 95 FFs in the engine. 32 LUTRAMs are included in the LUT total. No BRAM or DSP. |
| [Constraints](constraints.rpt) | Zero unconstrained internal endpoints. The two switches and eight LEDs have explicit timing exceptions. |
| [Clock crossings](cdc.rpt) | Two reported safe endpoints, zero unsafe or unknown. |
| [Design rules](drc.rpt) / [Methodology](methodology.rpt) | Zero findings in these two reports. CFGBVS-1 and LUTAR-1 cleared. |

## Clock and placement

The [setup report](setup.rpt) traces the board clock from pin R4 through an input buffer to MMCME2_ADV_X1Y2, then BUFGCTRL_X0Y0. The global clock drives 247 loads. It reaches both the launching register and the capturing memory. The setup path reports −0.361 ns of clock skew after pessimism removal. The clock generation and distribution network is distinct from the data path below.

![Critical path by slice](../../docs/critical-path.png)

The address register at X6Y94 drives the quantity read at X6Y95. Despite those adjacent sites, the address net drives 46 loads and the reported connection takes 0.977 ns. The next connection costs 0.813 ns. The eight CARRY4 cells then run from X9Y93 to X9Y100, with only 0.001 ns of summed inter-cell routing at the report's displayed precision. After the select LUT at X11Y100 the path returns to memory at X10Y101. The worst [hold path](hold.rpt) is different, from a price register at X7Y93 to storage at X6Y93.

The previous run's worst setup path had 5.771 ns of data delay and +0.354 ns slack. This one has 5.504 ns and +0.284 ns slack. The endpoints, clock skew and setup requirements changed. Compare slack across the full design when experimenting with placement.

[Device screenshot](device.png) · [Logic close-up](logic.png) · [AMD global buffer reference](https://docs.amd.com/r/en-US/ug953-vivado-7series-libraries/BUFG)

## Reproduction

Use [the recheck script](../../recheck/verify_150.tcl) for this build. The original bitstream and checkpoint stay off GitHub. [SHA-256 fingerprints](SHA256SUMS) identify the uploaded files under their local Vivado names. Host names and local directories were removed from report headers. The report data is unchanged. The diagram can be regenerated with python3 verification/placement.py from the project root.
