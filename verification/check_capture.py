"""Compare the original Vivado ILA export with a fresh Nexys Video simulation."""
import csv
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
EVIDENCE = ROOT / "docs" / "data" / "ila100"
FIELDS = "accept done error bid ask bid_valid ask_valid pass fail op id qty".split()


def decode(path):
    rows = []
    with path.open(encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f)
        header = next(reader)
        radix = next(reader)
        if header[3:] != ["accept_event", "done", "best_bid[31:0]", "best_ask[31:0]", "event_detail[70:0]"] or radix[3:] != ["HEX"] * 5:
            raise ValueError("Use the five-probe Vivado hex export.")
        for n, row in enumerate(reader):
            if list(map(int, row[:3])) != [n, n, int(n == 32)]:
                raise ValueError(f"Unexpected sample index or trigger at {n}")
            accept, done, bid, ask, detail = (int(x, 16) for x in row[3:])
            flags = [(detail >> i) & 1 for i in range(5)]
            op = detail >> 69
            order_id = (detail >> 37) & 0xffffffff
            qty = (detail >> 5) & 0xffffffff
            rows.append([accept, done, flags[0], bid, ask, *flags[1:], op, order_id, qty])
    return rows


def simulate():
    BUILD.mkdir(exist_ok=True)
    binary = BUILD / "ila_window"
    subprocess.run(["iverilog", "-g2012", "-s", "ila_window", "-o", binary,
                    *sorted((ROOT / "hw" / "rtl").glob("*.sv")), ROOT / "verification/tb/ila_window.sv"], check=True)
    result = subprocess.run(["vvp", binary], capture_output=True, text=True, check=True)
    (BUILD / "ila_sim.csv").write_text(result.stdout)
    reader = csv.reader(result.stdout.splitlines())
    if next(reader) != ["sample", *FIELDS]:
        raise ValueError("Unexpected simulation columns")
    rows = []
    for n, row in enumerate(reader):
        if int(row[0]) != n or len(row) != 13:
            raise ValueError(f"Invalid simulation row at {n}")
        rows.append(list(map(int, row[1:])))
    return rows


def compare(samples, reference):
    if len(samples) != 1024 or len(reference) != 1024:
        raise ValueError("Expected 1024 ILA samples and 1024 simulation samples")
    for i, (actual, expected) in enumerate(zip(samples, reference)):
        for name, a, b in zip(FIELDS, actual, expected):
            if a != b:
                raise ValueError(f"Sample {i}, {name}: hardware {a}, simulation {b}")
    signals = dict(zip(FIELDS, zip(*samples)))
    for field, positions in (("accept", [32,69,106,143,166,190]), ("done", [68,105,142,165,189,213])):
        if [n for n, value in enumerate(signals[field]) if value] != positions:
            raise ValueError(f"Unexpected {field} pulses")
    if any(signals["error"]) or any(signals["fail"]) or signals["pass"] != (0,)*214 + (1,)*810:
        raise ValueError("Unexpected replay status")


if __name__ == "__main__":
    samples = decode(EVIDENCE / "NAS-replay.csv")
    compare(samples, simulate())
    print("PASS | 1024 samples x 12 fields = 12288 comparisons, 0 mismatches")
    print("100 MHz | 6 commands accepted, 6 completed, 0 errors")
    print("Trigger at sample 32, PASS high from 214 through 1023")
