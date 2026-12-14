"""Judge passive APB4 samples using HDS §6.2, §15.2 and IHI 0024D §3."""

import argparse
import csv
from dataclasses import dataclass
import json
from pathlib import Path


@dataclass(frozen=True)
class Sample:
    sample: int
    reset_n: int
    select: int
    enable: int
    ready: int
    error: int
    write: int
    address: int
    write_data: int
    read_data: int
    strobes: int
    protection: int


def descriptor(sample):
    return (sample.address, sample.write, sample.strobes, sample.protection,
            sample.write_data if sample.write else None)


def check(samples):
    hits = dict.fromkeys(("A_APB_SETUP", "A_APB_HOLD", "A_APB_STROBE",
                          "A_APB_COMPLETE", "A_APB_WAIT", "A_APB_RESET_CANCEL"), 0)
    errors = []
    transfers = []
    current = None
    previous_sample = -1
    wait_count = 0
    for sample in samples:
        if sample.sample != previous_sample + 1:
            errors.append({"check": "TRACE_SEQUENCE", "sample": sample.sample})
        previous_sample = sample.sample
        if not sample.reset_n:
            if current is not None:
                hits["A_APB_RESET_CANCEL"] += 1
            current = None
            continue
        if sample.select:
            hits["A_APB_STROBE"] += 1
            if sample.address & 3 or sample.strobes != (15 if sample.write else 0):
                errors.append({"check": "A_APB_STROBE", "sample": sample.sample})
        if current is None:
            if sample.enable:
                errors.append({"check": "A_APB_SETUP", "sample": sample.sample})
            if sample.select and not sample.enable:
                current = descriptor(sample)
                wait_count = 0
                hits["A_APB_SETUP"] += 1
            continue
        hits["A_APB_HOLD"] += 1
        if not sample.select or not sample.enable or current != descriptor(sample):
            errors.append({"check": "A_APB_HOLD", "sample": sample.sample})
            current = None
        elif sample.ready:
            hits["A_APB_COMPLETE"] += 1
            transfers.append({"sample": sample.sample, "address": sample.address,
                              "write": bool(sample.write), "error": bool(sample.error),
                              "wait_cycles": wait_count,
                              "data": sample.write_data if sample.write else sample.read_data})
            current = None
        else:
            hits["A_APB_WAIT"] += 1
            wait_count += 1
    if current is not None:
        errors.append({"check": "A_APB_COMPLETE", "sample": previous_sample})
    if previous_sample < 0:
        errors.append({"check": "TRACE_EMPTY", "sample": None})
    return {"hits": hits, "errors": errors, "transfers": transfers,
            "unexercised": [key for key, count in hits.items() if not count]}


def load_samples(path):
    with path.open(newline="", encoding="utf-8") as stream:
        for row in csv.DictReader(stream):
            yield Sample(**{key: int(value) for key, value in row.items()})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    result = check(load_samples(args.trace))
    with args.out.open("x", encoding="utf-8") as stream:
        json.dump(result, stream, indent=2)
        stream.write("\n")
    print(f"{len(result['transfers'])} APB completions, {len(result['errors'])} checker errors")
    return bool(result["errors"])


if __name__ == "__main__":
    raise SystemExit(main())
