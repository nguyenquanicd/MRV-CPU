#!/usr/bin/env python3
"""Measure generic cell count and topological depth on matched CPU netlists."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
import json
from pathlib import Path
import re
import subprocess
from zipfile import ZipFile

from regression import ROOT, TOP, rtl_files, run, tool_env


def measure(directory, parameters, work, env):
    work.mkdir(parents=True, exist_ok=True)
    # ABC needs a normal filesystem path with no sandbox punctuation.
    env = env | {name: str(work) for name in ("TMP", "TEMP", "TMPDIR")}
    args = " ".join(f"-G{k}={v}" for k, v in parameters.items())
    filelist = work / "sources.f"
    filelist.write_text("".join(f"{json.dumps(path.as_posix())}\n" for path in rtl_files(directory)),
                        encoding="utf-8")
    script = (f"read_slang --top {TOP} {args} -f sources.f; "
              f"synth -top {TOP} -flatten -noabc; abc -g simple; stat; ltp -noff")
    status, output = run(work / "yosys.log", ["yosys", "-Q", "-T", "-m", "slang", "-p", script],
                         work, env, timeout=180)
    cells = re.findall(r"^\s*(\d+) cells\s*$", output, re.MULTILINE)
    levels = re.findall(r"Longest topological path[^\n]+length=(\d+)", output)
    if status or not cells or not levels:
        raise RuntimeError(f"Measurement failed; see {work / 'yosys.log'}")
    return {"label": work.name, "cells": int(cells[-1]), "levels": int(levels[-1])}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--tool-bin", type=Path)
    parser.add_argument("--jobs", type=int, default=2)
    options = parser.parse_args()
    output = options.out.resolve()
    output.mkdir(parents=True, exist_ok=True)
    suite = Path.home() / "Tools/oss-cad-suite/bin"
    env = tool_env(options.tool_bin or (suite if suite.is_dir() else None))
    jobs = []
    for name, revision in [("single_cycle", "eea0028"), ("multi_cycle", "8a8eda6"),
                           ("merged16", "19ceee0")]:
        snapshot = output / "snapshots" / name
        if not snapshot.exists():
            archive = subprocess.check_output(["git", "archive", "--format=zip", revision, "rtl"],
                                              cwd=ROOT)
            with ZipFile(BytesIO(archive)) as staged:
                staged.extractall(snapshot)
        if name == "merged16":
            for multi in (0, 1):
                params = dict(PARA_COMPACT_REGS=1, PARA_BIT_IMM=1, PARA_MULTI_CYCLE=multi)
                jobs.append((snapshot, params, output / f"merged16-M{multi}", env))
        else:
            jobs.append((snapshot, {}, output / f"{name}-baseline", env))
            jobs.append((ROOT / name, {}, output / f"{name}-reviewed", env))
    for cycles in (1, 2, 3, 4):
        for biu in (0, 1):
            for macro in (0, 1):
                if cycles == 1 and macro:
                    continue
                params = dict(PARA_MULTI_CYCLE=int(cycles != 1), PARA_MULTI_CYCLES=cycles,
                              PARA_FETCH_VIA_BIU=biu, PARA_ROM_SYNC=macro)
                jobs.append((ROOT / "configurable_cpu", params,
                             output / f"S{cycles}-B{biu}-R{macro}", env))
    with ThreadPoolExecutor(max_workers=options.jobs) as pool:
        rows = list(pool.map(lambda args: measure(*args), jobs))
    (output / "metrics.json").write_text(json.dumps(rows, indent=2) + "\n", encoding="utf-8")
    for row in rows:
        print(f"{row['label']:<24} {row['cells']:>5} cells | {row['levels']:>3} levels")


if __name__ == "__main__":
    main()
