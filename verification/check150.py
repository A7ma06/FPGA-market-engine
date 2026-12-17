"""Check 48 commands, quotes, status, timing in cycles and the clock ratio."""
import csv
import re
import argparse
from subprocess import run
from pathlib import Path

import order_book as book

ROOT = Path(__file__).resolve().parents[1]
book.DEPTH = 16


def require(ok, message):
    if not ok:
        raise ValueError(message)


def commands():
    # Read just the command columns. Expected results come from the software book.
    rows = []
    for line in (ROOT / "hw/rtl/replay48.sv").read_text().splitlines():
        match = re.search(r"(\d+): vector = row\((.*)\);", line)
        if match:
            require(int(match[1]) == len(rows), "Non-sequential test table")
            fields = [x.strip() for x in match[2].split(",")]
            op = ["ADD", "CANCEL", "TRADE", "INVALID"].index(fields[0])
            rows.append((op, *map(int, fields[1:5])))
    require(len(rows) == 48, "Missing test vectors")
    return rows


def check(path):
    vectors = commands()
    with path.open(encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f)
        header, radix = next(reader), next(reader)
        require(len(header) == 8 and radix[3:] == ["HEX"] * 5, "Export all five probes in HEX")
        rows = list(reader)
    require(len(rows) == 2048, "Use a 2048-sample window")
    orders = {}
    quote = book.best_prices(orders)
    pending = None
    completed = rejected = 0
    edges = []
    ref = None
    pass_at = None
    payload = []
    for n, row in enumerate(rows):
        require(len(row) == 8 and list(map(int, row[:3])) == [n, n, int(n == 32)],
                f"Sample {n}: check trigger position 32")
        accept, done, bid, ask, detail = (int(x, 16) for x in row[3:])
        # The reference counter runs through reset. Its phase can differ between runs.
        payload.append((accept, done, bid, ask, detail & ~(1 << 5)))
        err, bv, av, passed, failed, tick = [(detail >> k) & 1 for k in range(6)]
        idx = (detail >> 6) & 63
        word = detail >> 12
        if ref is not None and tick != ref:
            edges.append(n)
        ref = tick
        require(not failed and accept in (0, 1) and done in (0, 1), f"Bad status at {n}")
        require(not err or done, f"Error outside done at {n}")
        if accept:
            require(pending is None and idx == completed < 48 and not done, f"Unexpected acceptance at {n}")
            require(n == (32 if not completed else last_done + 3), f"Command spacing at {n}")
            op, ident, price, qty, side = vectors[idx]
            packed = (op << 126) | (1 << 118) | (ident << 86) | (price << 54) | (qty << 22) | side
            require(word == packed, f"Wrong command {idx} at {n}")
            pending = (n, packed, book.update(orders, *vectors[idx]))
        if pending is not None:
            start, packed, expected_err = pending
            require(word == packed and idx == completed, f"Command changed at {n}")
        if done:
            require(pending is not None and err == expected_err, f"Unexpected response at {n}")
            require((20 if err else 21) <= n - start <= 36 and (op != book.ADD or err or n - start == 36),
                    f"Unexpected latency at {n}")
            quote = book.best_prices(orders)
            rejected += err
            completed += 1
            pending = None
            last_done = n
            if completed == 48:
                pass_at = n + 2
        require((bid, ask, bv, av) == quote, f"Quote mismatch at {n}")
        require(passed == (pass_at is not None and n >= pass_at), f"PASS mismatch at {n}")

    require((completed, rejected, pass_at) == (48, 9, 1703), "Incomplete or mistimed replay")
    require(len(edges) >= 84 and all(23 <= b-a <= 25 for a,b in zip(edges, edges[1:])),
            "Reference edge spacing is inconsistent with 150 MHz")
    ratio = (edges[-1] - edges[0]) / (16 * (len(edges)-1))
    require(abs(ratio - 1.5) < 0.002, "Check the measured clock ratio")
    print(f"PASS: {path.name} | 48 responses, 39 updates, 9 expected rejections")
    print(f"Final BBO {quote[0]} / {quote[1]} | PASS from sample {pass_at}")
    print(f"Clock ratio {ratio:.5f} | {100*ratio:.2f} MHz assuming a 100 MHz reference")
    return payload


def simulate():
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    target = build / "tb_capture150"
    output = build / "ila150_sim.csv"
    output.unlink(missing_ok=True)
    tb = ROOT / "verification/tb"
    # test_fast contains the simulation-only MMCM and BUFG models.
    sources = sorted((ROOT / "hw/rtl").glob("*.sv"))
    sources += [ROOT / "hw/vivado/capture150_top.sv", tb / "test_fast.sv", tb / "tb_capture150.sv"]
    run(["iverilog", "-g2012", "-s", "tb_capture150", "-o", target, *sources], check=True, cwd=ROOT)
    run(["vvp", target], check=True, cwd=ROOT)
    return check(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", nargs="?", type=Path, default=ROOT / "docs/data/ila150/replay_014837.csv")
    parser.add_argument("--simulate", action="store_true", help="Also compare each sample to Icarus")
    args = parser.parse_args()
    hardware = check(args.capture)
    if args.simulate:
        for n, (actual, expected) in enumerate(zip(hardware, simulate())):
            require(actual == expected, f"RTL mismatch at sample {n}")
        print("PASS: 2048 samples match RTL. Reference clock phase checked separately by edge spacing.")
