# From an order book to a networked market data engine

The existing core accepts a custom 128-bit message. The stages below are proposals. Each ends with an observable test.

## 1 · Establish the Artix-7 baseline

The 16-slot demo passed routed timing at 150 MHz. The independent 100 MHz ILA build captured all six transactions and matched RTL simulation across the full window. A physical replay at 150 MHz remains open.

## 2 · Reduce quote latency

Use the 150 MHz timing report to identify the next slow path. One candidate is a two-bank scanner reading alternating slots in parallel. Another is to avoid a rescan after a rejected update by keeping the previous quote. Compare valid traffic separately since the rejection shortcut cannot speed up the valid-only benchmark.

For larger books, evaluate a pipelined reduction tree, indexed order lookup and synchronous BRAM. A BRAM design must account for read latency, port contention and collisions. Keep 16, 64 and 256 as regression points. Treat 1,024 live orders as a future experiment. Measure minimum input spacing on dependent updates to the same ID.

## 3 · Rust replay and 1 GbE

Start with a Rust command-line program that packs the current command format into deterministic binary test vectors. Compare bytes with the Python encoder. Send numbered UDP datagrams over a private test link to the Nexys Video. Add Ethernet, IPv4 and UDP reception, clock-domain crossing, buffering and counters for malformed frames and overflow.

Return the sequence number, quote, status and FPGA cycle counts to the host. Compare each result with the Python reference. Report host round-trip time separately from core latency. Increase the packet rate until loss appears and record the first bottleneck.

## 4 · MoldUDP64 and Nasdaq TotalView-ITCH 5.0

Use synthetic packets first, then permitted historical samples. Separate UDP framing from the MoldUDP64 session, sequence number and length-prefixed message blocks. Handle multiple messages per packet, gaps, duplicates, heartbeats and end of session. Suppress stale output on a gap until a defined recovery or replay completes.

Start with one instrument. Support A/F adds, E/C executions, X partial cancellation, D deletion and U replacement. Preserve 64-bit order references. The current 32-bit ID field needs a wider internal event or a collision-safe mapping. The current CANCEL removes an entire order. Do not map partial cancels to that operation. Treat non-display trade prints separately from executions against displayed orders.

Check every supported event against an independent decoder and book. Count unsupported messages. Test truncation, byte order, replacement IDs, price ties and side validity. Extend to multiple books only after verifying per-symbol isolation.

## 5 · Quote analytics and decision output

Calculate spread, midpoint and top-level quantities using explicit price units and rounding. Emit a deterministic paper signal only when both sides and the sequence state are valid. Record the event that triggered each decision. Compare hardware with a software replay, including missing and crossed quotes. Keep the system offline.

## 6 · Move to 10 GbE

Choose a higher-performance board only after profiling the 1 GbE path. Shortlist boards with a documented 10 GbE-capable transceiver lane and reference clock, a routed SFP+ cage, usable MAC/PCS support, a compatible Vivado licence and available host NIC and cables. Check the complete link cost before buying.

Bring up link and loopback first. Adapt the receiver to a wider stream, including partial final words and packet boundaries. Track FIFO high-water marks, dropped frames, sequence gaps, sustained messages/s and p50/p99 latency on identical traces. A 10 GbE link alone says nothing about the sustainable book update rate.

## Protocol references

- [Nasdaq TotalView-ITCH 5.0](https://www.nasdaqtrader.com/content/technicalsupport/specifications/dataproducts/NQTVITCHSpecification_5.0.pdf)
- [MoldUDP64](https://nasdaqtrader.com/content/technicalsupport/specifications/dataproducts/moldudp64.pdf)
- [Digilent Nexys Video](https://digilent.com/reference/_media/nexys-video/nexysvideo_rm.pdf)
