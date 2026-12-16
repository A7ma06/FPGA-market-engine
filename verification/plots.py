from pathlib import Path

import matplotlib.pyplot as plt
import pandas as pd

BUILD = Path(__file__).resolve().parents[1] / "build" / "market"
RED = "#ff485d"
WHITE = "#f8f7f9"
GREY = "#b3b2bd"
BLACK = "#0e0e12"


def plot_results(df, rate):
    fig, (ax, bx) = plt.subplots(1, 2, figsize=(13, 4.7), facecolor=BLACK)
    fig.subplots_adjust(left=0.075, right=0.97, top=0.72, bottom=0.17, wspace=0.25)

    for panel in (ax, bx):
        panel.set_facecolor(BLACK)
        panel.spines[:].set_visible(False)
        panel.tick_params(colors=GREY, length=0, pad=8, labelsize=11)
        panel.set_axisbelow(True)
        panel.grid(axis="y", color="#33333b")
        panel.xaxis.label.set_color(GREY)

    # Show the fraction of quotes published by each cycle.
    counts = df.cycles.value_counts().sort_index()
    percent = 100 * counts.cumsum() / len(df)
    ax.step(percent.index, percent, where="post", color=RED, linewidth=2.5)
    ax.fill_between(percent.index, percent, step="post", color=RED, alpha=0.12)
    ax.scatter(percent.index, percent, color=RED, s=20, clip_on=False)
    ax.set_xticks(range(df.cycles.min(), df.cycles.max() + 1, 3))
    ax.set_yticks([0, 25, 50, 75, 100], ["0%", "25%", "50%", "75%", "100%"])
    ax.set_ylim(0, 103)
    ax.set_xlabel("Cycles after acceptance", fontsize=12, labelpad=10)
    ax.set_title("Quotes published", color=WHITE, loc="left", fontsize=17, pad=16)

    # Average over gaps between handshakes, including time spent waiting for ready.
    window = 250
    rolling = 1000 / df.accepted_ns.diff().rolling(window).mean()
    bx.plot(df.message, rolling, color=RED, linewidth=1.6)
    bx.axhline(rate, color=WHITE, linestyle="--", linewidth=1.3, label=f"Overall  {rate:.3f} M/s")
    bx.legend(loc="upper right", facecolor=BLACK, labelcolor=WHITE, edgecolor="none", fontsize=11)
    bx.set_xlim(0, len(df))
    bx.margins(y=0.16)
    bx.set_xlabel("Message number", fontsize=12, labelpad=10)
    bx.set_title("Throughput  /  million updates per second", color=WHITE, loc="left", fontsize=15, pad=16)

    fig.text(0.075, 0.91, "01    /    QUOTE LATENCY", color=RED, weight="bold", fontsize=11)
    fig.text(0.572, 0.91, f"02    /    {window}-INTERVAL ROLLING RATE", color=RED, weight="bold", fontsize=11)
    fig.savefig(BUILD / "performance.png", dpi=150)
    plt.close(fig)


def report():
    mixed = pd.read_csv(BUILD / "mixed.csv")
    df = pd.read_csv(BUILD / "benchmark.csv")
    print(f"Mixed stream: {len(mixed):,} checked, {mixed.error.sum():,} expected rejections")

    if len(df) < 2 or df.error.any() or not (df.accepted_ns.diff().dropna() > 0).all():
        raise ValueError("Expected valid updates with increasing timestamps")

    # The first and last acceptance enclose N - 1 intervals.
    elapsed_ns = df.accepted_ns.iloc[-1] - df.accepted_ns.iloc[0]
    rate = 1000 * (len(df) - 1) / elapsed_ns

    rows = []
    for name, group in [*df.groupby("command"), ("ALL", df)]:
        cycles = group.cycles
        p50, p95, p99 = cycles.quantile([0.50, 0.95, 0.99], interpolation="higher")
        rows.append([name, len(group), cycles.min(), cycles.mean(), p50, p95, p99, cycles.max()])

    summary = pd.DataFrame(rows, columns=["command", "count", "min", "mean", "p50", "p95", "p99", "max"])
    print(summary.round(2).to_string(index=False))
    print(f"{rate:.4f} million updates/s over {elapsed_ns:,} ns of simulated time")
    summary.to_csv(BUILD / "latency_cycles.csv", index=False, float_format="%.4f")
    plot_results(df, rate)


if __name__ == "__main__":
    report()
