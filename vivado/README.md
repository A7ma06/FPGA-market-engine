# Nexys Video clock and capacity tests

This branch targets the Digilent Nexys Video, XC7A200T-1SBG484C. The default book holds 16 live orders. A single DEPTH parameter sets the memory size, address widths and search limits. The DE0-Nano demo keeps its original settings.

**Status** • The RTL and board wrapper passed simulation. Vivado implementation, post-route timing and physical replay remain unverified.

## Find a faster clock for the 16-slot demo

From the repository root in a Vivado command shell, run

```sh
vivado -mode batch -source vivado/sweep.tcl
```

The [sweep](sweep.tcl) tries 300 down to 100 MHz in 25 MHz steps. Each attempt uses a fresh implementation. The first build with timed paths at the requested frequency and nonnegative setup, hold and pulse-width slacks gets a bitstream. For a single attempt, append `-tclargs 200` to the command.

- Check `build/sweep_<timestamp>/results.csv`. FAIL means a timing check failed. ERROR means the run was inconclusive. This is a discrete search for a working target, so a pass gives a lower bound on the achievable clock.
- Review the selected folder's `clocks.rpt`, `timing.rpt`, `route.rpt` and `utilisation.rpt`. Check for missing clocks, unintended unconstrained paths and implementation warnings before programming the printed `market.bit` in Hardware Manager.
- Use the LED procedure below. The first ADD should still take 36 cycles. Latency in ns is 36,000 divided by the selected frequency in MHz. For example, 200 MHz gives 180 ns. The six-message demo does not measure sustained throughput.

The board input constraint stays at 10 ns. [fast_top.sv](fast_top.sv) uses an MMCM and global clock buffers above 100 MHz and keeps the demo in reset until lock. The 100 MHz option bypasses the MMCM. See [AMD's MMCME2_BASE reference](https://docs.amd.com/r/en-US/ug953-vivado-7series-libraries/MMCME2_BASE). Clock ratios and replay behaviour were checked with a behavioural clock model. Vivado timing and physical operation remain unverified.

## Fixed 100 MHz build and LED test

From the repository root in a Vivado command shell with Artix-7 support, run

```sh
vivado -mode batch -source vivado/build.tcl -tclargs 16
```

Use 64 or 256 instead of 16 for the larger builds. Each build has its own directory under `build/nexys_<depth>/`. The [pin constraints](nexys_video.xdc) follow [Digilent's master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-Video-Master.xdc).

1. Check the current run completed successfully and inspect `timing.rpt`, `route.rpt` and `utilisation.rpt`. Confirm setup and hold meet timing and review any unconstrained paths. A failed run may leave files from an earlier build.
2. Connect the powered board by USB JTAG. In Hardware Manager, open the target and program the XC7A200T with the new `market.bit`.
3. Set SW1 and SW0 low. Press and release CPU RESET. The controller runs the same six messages as the DE0-Nano. LED0 blinks, LED1 latches pass and LED2 latches fail. LED3 indicates busy for only a few microseconds.
4. Read the first ADD latency from the LEDs. With SW1 low and SW0 high, LED7 through LED0 show the low byte. Reverse the switches to see the high byte. Multiply the high byte by 256 and add the low byte. Each cycle is 10 ns at 100 MHz.

| Slots | Expected high byte | Expected low byte | First ADD |
|---:|---:|---:|---:|
| 16 | 0x00 | 0x24 | 36 cycles |
| 64 | 0x00 | 0x84 | 132 cycles |
| 256 | 0x02 | 0x04 | 516 cycles |

This counter measures one command. The throughput benchmark below uses a much longer simulated stream.

## Depth comparison in RTL simulation

| Clock | Slots | Median quote | p99 quote | Million updates/s |
|---:|---:|---:|---:|---:|
| 50 MHz | 16 | 600 ns | 720 ns | 1.581 |
| 100 MHz | 16 | 300 ns | 360 ns | 3.162 |
| 200 MHz | 16 | 150 ns | 180 ns | 6.325 |
| 100 MHz | 64 | 780 ns | 1,320 ns | 1.006 |
| 100 MHz | 256 | 2,700 ns | 5,160 ns | 0.270 |

All runs use the same 10,000 valid commands, seed 42, at most 16 live orders and 9,999 acceptance intervals. The fixed workload isolates the extra scan cost. The 16- and 64-slot runs used cocotb with full book comparisons. The 256-slot run used an Icarus replay of the same Python-generated messages with quote, flag and error checks. The separate capacity test fills every slot at each depth.

For a successful ADD the manager checks all D slots for duplicates and the scanner reads all D slots again. Including control cycles, latency is **2D + 4**. A successful cancel or trade at zero-based slot i takes **D + i + 5** cycles. The next acceptance follows two cycles after the quote. The shared read port limits throughput as the book grows.

## Reproduce

Install the [Python requirements](../verification/requirements.txt) and Icarus Verilog. The runner accepts 16, 64 or 256 slots and 50, 100 or 200 MHz. These are ideal-clock simulations of the core. Each invocation replaces the local results in `build/market/`. The 256-slot cocotb run checks the full store on every message and can take several minutes.

```sh
python -m pip install -r verification/requirements.txt
python verification/run.py --mhz 100 --depth 16
python verification/run.py --mhz 200 --depth 16
python verification/run.py --mhz 100 --depth 64
python verification/run.py --mhz 100 --depth 256
```

For the capacity and LED checks, run these from the root and change both depth overrides to try another size.

```sh
iverilog -g2012 -s tb_depth -Ptb_depth.DEPTH=256 -o build/depth rtl/*.sv tb/tb_depth.sv
vvp build/depth
iverilog -g2012 -s tb_nexys -Ptb_nexys.DEPTH=256 -o build/board rtl/*.sv tb/tb_nexys.sv
vvp build/board
```
