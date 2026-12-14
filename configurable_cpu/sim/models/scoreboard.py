"""Compare ordered predicted and observed architectural effect records."""

from dataclasses import asdict
from itertools import zip_longest

from isa_model import Effect


def reconcile(expected, observed):
    """Match (reset epoch, retirement order, effect); detect extras and omissions."""
    missing = object()
    mismatches = []
    matches = 0
    for index, (want, got) in enumerate(zip_longest(expected, observed, fillvalue=missing)):
        if want is not missing and got is not missing and want == got:
            matches += 1
            continue
        def describe(item):
            if item is missing:
                return None
            epoch, order, effect = item
            return {"epoch": epoch, "order": order,
                    "effect": asdict(effect) if isinstance(effect, Effect) else effect}
        mismatches.append({"record": index, "expected": describe(want), "actual": describe(got)})
    return {"matches": matches, "mismatches": mismatches, "unexercised": matches == 0 and not mismatches}
