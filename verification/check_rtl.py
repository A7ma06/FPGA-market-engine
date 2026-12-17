"""Run the directed SystemVerilog tests with Icarus on Windows or Linux."""
from pathlib import Path
from subprocess import run

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
RTL = sorted((ROOT / "hw/rtl").glob("*.sv"))


def test(top, *params):
    sources = RTL + [ROOT / "verification/tb" / (top + ".sv")]
    if top == "test_fast":
        sources.append(ROOT / "hw/vivado/fast_top.sv")
    binary = BUILD / top
    run(["iverilog", "-g2012", "-s", top, *params, "-o", binary, *sources], check=True)
    run(["vvp", binary], check=True)


if __name__ == "__main__":
    BUILD.mkdir(exist_ok=True)
    test("tb_market_top")
    for depth in (16, 64, 256):
        for top in ("tb_depth", "tb_nexys"):
            test(top, f"-P{top}.DEPTH={depth}")
    for mhz in (100, 125, 130, 135, 140, 145, 150):
        test("test_fast", f"-Ptest_fast.MHZ={mhz}")
