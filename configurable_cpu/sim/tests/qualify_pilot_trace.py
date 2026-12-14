"""Qualification replay for T02/T03 on a retained passive APB pin trace.

The existing test's operands and response script are input vectors. Predictions
come from the independent HDS instruction model, not from observed read data.
"""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "models"))
from apb_checker import check, load_samples
from isa_model import CPU
from scoreboard import reconcile


def i_type(immediate, rs1, funct3, rd, opcode):
    return (immediate & 0xfff) << 20 | rs1 << 15 | funct3 << 12 | rd << 7 | opcode


def expected_transfers():
    core = CPU()
    for word in (
        i_type(7, 0, 0, 1, 0x13),
        i_type(0x285, 1, 1, 2, 0x13),
        i_type(0x481, 2, 1, 3, 0x13),
        i_type(0x485, 3, 5, 4, 0x13),
        0x200002b7,  # lui x5,0x20000
    ):
        assert core.step(word).retired
    store = core.step(3 << 20 | 5 << 15 | 2 << 12 | 0x23)
    write, address, data = store.bus_command
    load = core.step(i_type(0, 5, 2, 6, 0x03), apb_read=data)
    load_write, read_addr, _ = load.bus_command
    failure_core = CPU()
    failure_core.step(0x200002b7)
    failure_core.step(i_type(9, 0, 0, 6, 0x13))
    failure = failure_core.step(i_type(0, 5, 2, 6, 0x03), apb_error=True)
    failure_write, fault_addr, _ = failure.bus_command
    return {
        1: [],
        2: [
            {"write": write, "address": address, "data": data, "error": False, "wait_cycles": 2},
            {"write": load_write, "address": read_addr, "data": data, "error": False, "wait_cycles": 2},
        ],
        3: [
            {"write": failure_write, "address": fault_addr, "data": None, "error": True, "wait_cycles": 2},
        ],
    }


def observed_transfers(samples):
    result = check(samples)
    if result["errors"]:
        raise ValueError("APB protocol-check failures prevent qualification")
    epochs = {}
    epoch = 0
    previous_active = False
    for sample in samples:
        if sample.reset_n and not previous_active:
            epoch += 1
        previous_active = bool(sample.reset_n)
        epochs[sample.sample] = epoch
    transfers = defaultdict(list)
    for record in result["transfers"]:
        item = record.copy()
        epoch = epochs[item.pop("sample")]
        if item["error"] and not item["write"]:
            item["data"] = None  # Read response data on an unsuccessful transfer is not judged.
        transfers[epoch].append(item)
    return transfers, epoch


def qualify(samples):
    expected = expected_transfers()
    observed, epoch_count = observed_transfers(samples)
    if epoch_count < max(expected):
        raise ValueError("T01–T03 reset epochs are missing")

    def compare(left, right):
        return reconcile(
            [(epoch, i, item) for epoch in expected for i, item in enumerate(left.get(epoch, []))],
            [(epoch, i, item) for epoch in expected for i, item in enumerate(right.get(epoch, []))],
        )

    result = compare(expected, observed)
    faults = {}
    # Mutate copies of measured traces, never force an internal DUT signal.
    for name, index, field, value in (
        ("changed_store_data", 0, "data", 0xdead),
        ("changed_read_address", 1, "address", 0x20000004),
        ("changed_wait_count", 0, "wait_cycles", 1),
    ):
        corrupt = {epoch: [dict(item) for item in observed[epoch]] for epoch in expected}
        if len(corrupt[2]) > index:
            corrupt[2][index][field] = value
        faults[name] = bool(compare(expected, corrupt)["mismatches"])
    lost = {epoch: list(observed.get(epoch, [])) for epoch in expected}
    lost[3] = []
    faults["missing_completion"] = bool(compare(expected, lost)["mismatches"])
    return {**result, "checked_epochs": list(expected), "injected_trace_faults": faults,
            "expected_by_epoch": expected,
            "observed_by_epoch": {epoch: observed.get(epoch, []) for epoch in expected}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    result = qualify(list(load_samples(args.trace)))
    result["trace_sha256"] = hashlib.sha256(args.trace.read_bytes()).hexdigest()
    result["passed"] = (not result["mismatches"] and not result["unexercised"]
                        and all(result["injected_trace_faults"].values()))
    with args.out.open("x", encoding="utf-8") as stream:
        json.dump(result, stream, indent=2)
        stream.write("\n")
    print(f"Matched {result['matches']} transfers; trace fault checks {result['injected_trace_faults']}")
    return not result["passed"]


if __name__ == "__main__":
    raise SystemExit(main())
