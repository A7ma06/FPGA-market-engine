import os

ADD, CANCEL, TRADE = 0, 1, 2
SELL, BUY = 0, 1
DEPTH = int(os.getenv("BOOK_DEPTH", "16"))
MAX_PRICE = 0xffffffff


# orders[order_id] = (side, price, quantity)
# Return the error flag. A rejected message leaves the book unchanged.
def update(orders, kind, order_id, price, quantity, side):
    if kind == ADD:
        if order_id in orders or len(orders) == DEPTH or quantity == 0:
            return True
        orders[order_id] = (side, price, quantity)

    elif kind == CANCEL:
        if order_id not in orders:
            return True
        del orders[order_id]

    elif kind == TRADE:
        if order_id not in orders:
            return True

        side, price, remaining = orders[order_id]
        if quantity == 0 or quantity > remaining:
            return True

        if quantity == remaining:
            del orders[order_id]
        else:
            orders[order_id] = (side, price, remaining - quantity)

    else:
        return True

    return False


def best_prices(orders):
    bids = [p for side, p, qty in orders.values() if side == BUY]
    asks = [p for side, p, qty in orders.values() if side == SELL]

    # Price 0 can be a valid bid, so check the flags separately.
    return max(bids, default=0), min(asks, default=MAX_PRICE), bool(bids), bool(asks)
