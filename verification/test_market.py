import csv
import os
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge
from cocotb.utils import get_sim_time

from order_book import ADD, CANCEL, TRADE, BUY, DEPTH, MAX_PRICE, update, best_prices

SEED = 42
N = 10_000
PERIOD_NS = int(os.getenv("PERIOD_NS", "20"))
SYMBOL = 1
NAMES = ["ADD", "CANCEL", "TRADE", "RESERVED"]


def random_price(rng):
    side = rng.randrange(2)
    price = rng.randint(90, 100) if side == BUY else rng.randint(101, 110)
    return side, price


def mixed_message(rng, orders, new_id):
    # Mix fresh IDs with live ones so we get partial trades and duplicate adds.
    roll = rng.randrange(100)
    if roll < 43:
        side, price = random_price(rng)
        if rng.randrange(50) == 0:
            price = 0 if side == BUY else MAX_PRICE
        if orders and rng.randrange(12) == 0:
            new_id = rng.choice(list(orders))
        return ADD, new_id, price, rng.randint(0, 50), side

    if roll >= 98:
        return 3, new_id, 0, 0, 0

    order_id = new_id
    if orders and rng.randrange(10) != 0:
        order_id = rng.choice(list(orders))

    if roll < 63:
        return CANCEL, order_id, 0, 0, 0

    qty = 1
    if order_id in orders:
        remaining = orders[order_id][2]
        qty = rng.choice([0, remaining + 1, remaining, remaining, rng.randint(1, remaining)])
    return TRADE, order_id, 0, qty, 0


def valid_message(rng, orders, new_id):
    roll = rng.randrange(100)
    # Replay the same workload at every depth, with at most 16 live orders.
    if not orders or (roll < 40 and len(orders) < min(16, DEPTH)):
        side, price = random_price(rng)
        return ADD, new_id, price, rng.randint(1, 100), side

    order_id = rng.choice(list(orders))
    if 40 <= roll < 60:
        return CANCEL, order_id, 0, 0, 0

    remaining = orders[order_id][2]
    qty = rng.choice([remaining, rng.randint(1, remaining)])
    return TRADE, order_id, 0, qty, 0


def pack(kind, order_id, price, quantity, side):
    return ((kind << 126) | (SYMBOL << 118) | (order_id << 86) |
            (price << 54) | (quantity << 22) | side)


def read_orders(store):
    # Compare by ID. The model doesn't need to know which slot the RTL picked.
    orders = {}
    for i in range(DEPTH):
        if int(store.valid_mem[i].value):
            order_id = int(store.order_id_mem[i].value)
            assert order_id not in orders, f"Duplicate ID {order_id}"
            assert int(store.symbol_id_mem[i].value) == SYMBOL
            orders[order_id] = (int(store.side_mem[i].value),
                                int(store.price_mem[i].value),
                                int(store.quantity_mem[i].value))
    return orders


async def run_stream(dut, message, filename):
    rng = random.Random(SEED)
    orders = {}
    results = []
    dut.rst.value = 1
    dut.in_valid.value = 0
    dut.in_data.value = 0
    cocotb.start_soon(Clock(dut.clk, PERIOD_NS, unit="ns").start())
    await FallingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.rst.value = 0
    await FallingEdge(dut.clk)

    msg = message(rng, orders, 1)
    dut.in_data.value = pack(*msg)
    dut.in_valid.value = 1

    # Sample ready on the accepting edge and settled outputs on falling edges.
    for i in range(1, N + 1):
        await RisingEdge(dut.clk)
        assert dut.in_ready.value == 1, f"Message {i} was not accepted"
        start = get_sim_time("ns")
        error = update(orders, *msg)
        context = f"Seed {SEED}, message {i}, {msg}"

        # Hold the next message stable while the engine is busy.
        await FallingEdge(dut.clk)
        if i < N:
            next_msg = message(rng, orders, i + 1)
            dut.in_data.value = pack(*next_msg)
        else:
            dut.in_valid.value = 0

        for cycles in range(2 * DEPTH + 16):
            assert dut.in_ready.value == 0, context
            if dut.done.value == 1:
                break
            assert dut.error.value == 0, context
            await FallingEdge(dut.clk)
        else:
            raise AssertionError(f"{context} timed out")

        quote = (int(dut.best_bid.value), int(dut.best_ask.value),
                 int(dut.best_bid_valid.value), int(dut.best_ask_valid.value))
        assert int(dut.error.value) == error, context
        expected = best_prices(orders)
        assert quote == expected, f"{context}, got {quote}, expected {expected}"
        actual = read_orders(dut.manager.store)
        assert actual == orders, f"{context}, got {actual}, expected {orders}"

        results.append([i, NAMES[msg[0]], int(error), len(orders), int(start), cycles])
        await FallingEdge(dut.clk)
        assert dut.done.value == 0 and dut.error.value == 0, context
        if i < N:
            msg = next_msg

    with open(filename, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["message", "command", "error", "depth", "accepted_ns", "cycles"])
        writer.writerows(results)
    dut._log.info("Checked %d messages against Python, seed %d", N, SEED)


@cocotb.test()
async def check_market(dut):
    await run_stream(dut, mixed_message, "mixed.csv")


@cocotb.test()
async def benchmark(dut):
    await run_stream(dut, valid_message, "benchmark.csv")
