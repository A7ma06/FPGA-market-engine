import argparse
import csv
import os
from math import ceil
from pathlib import Path

from cocotb_tools.runner import get_runner, get_results

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build" / "market"
MODULES = ["message_parser", "order_store", "order_manager", "bbo_engine", "market_top"]


def report():
    with (BUILD / "mixed.csv").open() as f:
        rejected = sum(int(row["error"]) for row in csv.DictReader(f))
    with (BUILD / "benchmark.csv").open() as f:
        rows = list(csv.DictReader(f))

    times = [int(row["accepted_ns"]) for row in rows]
    if len(times) < 2 or any(a >= b for a, b in zip(times, times[1:])):
        raise ValueError("Expected increasing acceptance times")
    if any(int(row["error"]) for row in rows):
        raise ValueError("Rejected command in valid stream")

    # N acceptances span N - 1 intervals.
    elapsed_ns = times[-1] - times[0]
    rate = 1000 * (len(rows) - 1) / elapsed_ns
    print(f"Mixed stream: {rejected:,} expected rejections")
    print(f"{rate:.4f} million updates/s over {elapsed_ns:,} ns of simulated time")
    with (BUILD / "latency_cycles.csv").open("w", newline="") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow("command count min mean p50 p95 p99 max".split())
        for name in ("ADD", "CANCEL", "TRADE", "ALL"):
            cycles = sorted(int(r["cycles"]) for r in rows if name == "ALL" or r["command"] == name)
            n = len(cycles)
            p50, p95, p99 = [cycles[ceil((n - 1) * p / 100)] for p in (50, 95, 99)]
            writer.writerow([name, n, cycles[0], f"{sum(cycles)/n:.4f}", p50, p95, p99, cycles[-1]])
            print(f"{name:6} {n:5} commands | p50 {p50}, p99 {p99} cycles")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--depth", type=int, choices=[16, 64, 256], default=16)
    parser.add_argument("--mhz", type=int, choices=[50, 100, 125, 200], default=125)
    args = parser.parse_args()
    os.environ["BOOK_DEPTH"] = str(args.depth)
    os.environ["PERIOD_NS"] = str(1000 // args.mhz)
    print(f"Simulating {args.depth} slots at {args.mhz} MHz", flush=True)

    BUILD.mkdir(parents=True, exist_ok=True)
    for name in ["benchmark.csv", "mixed.csv", "latency_cycles.csv"]:
        (BUILD / name).unlink(missing_ok=True)

    runner = get_runner("icarus")
    runner.build(sources=[ROOT / "hw" / "rtl" / (name + ".sv") for name in MODULES],
                 hdl_toplevel="market_top", parameters={"DEPTH": args.depth},
                 build_dir=BUILD, always=True)
    result = runner.test(hdl_toplevel="market_top", test_module="test_market",
                         test_dir=BUILD, build_dir=BUILD)
    tests, failed = get_results(result)
    if tests != 2 or failed:
        raise SystemExit("Market engine verification failed")

    report()
