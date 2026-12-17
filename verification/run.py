import argparse
import os
from pathlib import Path

from cocotb_tools.runner import get_runner, get_results

from plots import report

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build" / "market"
MODULES = ["message_parser", "order_store", "order_manager", "bbo_engine", "market_top"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--depth", type=int, choices=[16, 64, 256], default=16)
    parser.add_argument("--mhz", type=int, choices=[50, 100, 125, 200], default=125)
    args = parser.parse_args()
    os.environ["BOOK_DEPTH"] = str(args.depth)
    os.environ["PERIOD_NS"] = str(1000 // args.mhz)
    print(f"Simulating {args.depth} slots at {args.mhz} MHz", flush=True)

    BUILD.mkdir(parents=True, exist_ok=True)
    for name in ["benchmark.csv", "mixed.csv", "latency_cycles.csv", "performance.png"]:
        (BUILD / name).unlink(missing_ok=True)

    runner = get_runner("icarus")
    runner.build(sources=[ROOT / "rtl" / (name + ".sv") for name in MODULES],
                 hdl_toplevel="market_top", parameters={"DEPTH": args.depth},
                 build_dir=BUILD, always=True)
    result = runner.test(hdl_toplevel="market_top", test_module="test_market",
                         test_dir=BUILD, build_dir=BUILD)
    tests, failed = get_results(result)
    if tests != 2 or failed:
        raise SystemExit("Market engine verification failed")

    report()
