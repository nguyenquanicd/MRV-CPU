#!/usr/bin/env python3
"""Build and measure code coverage on the retained, unmodified HDS bench."""

import argparse
from collections import defaultdict
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

SIM = Path(__file__).resolve().parents[1]
ROOT = SIM.parents[1]
INPUTS = SIM / "env/pilot_sources.f"
MAIN = SIM / "env/coverage_main.cpp"
APB_CHECKER = SIM / "models/apb_checker.py"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def save_json(path, record):
    path.write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")


def total_size(folder):
    return sum(path.stat().st_size for path in folder.rglob("*") if path.is_file())


def run_step(work, name, argv, env, timeout, budget, record):
    argv = list(map(str, argv))
    print(f"{name}: {argv[0]}", flush=True)
    step = {"name": name, "argv": argv, "cwd": str(work), "timeout_s": timeout}
    record["steps"].append(step)
    started = time.monotonic()
    with (work / f"{name}.log").open("wb") as log:
        with subprocess.Popen(argv, cwd=work, env=env, stdout=log,
                              stderr=subprocess.STDOUT) as process:
            while process.poll() is None:
                try:
                    process.wait(timeout=0.5)
                except subprocess.TimeoutExpired:
                    pass
                if time.monotonic() - started > timeout:
                    step["stop_reason"] = "timeout"
                    process.kill()
                    break
                try:
                    result_size = total_size(work)
                except FileNotFoundError:
                    continue
                if (result_size > budget["expected_max_run_output_bytes"] or
                        shutil.disk_usage(work).free < budget["disk_stop_free_bytes"]):
                    step["stop_reason"] = "disk budget"
                    process.kill()
                    break
    step.update(exit_code=process.returncode, elapsed_s=round(time.monotonic()-started, 3))
    if process.returncode or "stop_reason" in step:
        raise RuntimeError(f"{name} failed; see {work / (name+'.log')}")


def read_points(path, input_rtl):
    """Parse Verilator point records and retain all DUT points including zero hits."""
    points = []
    point_pattern = re.compile(r"^C '(.*)' (\d+)$")
    suffixes = {"/"+name.replace("\\", "/") for name in input_rtl}
    for line in path.read_text(encoding="utf-8").split("\n"):
        match = point_pattern.fullmatch(line.rstrip("\r"))
        if not match:
            if line.startswith("C "):
                raise ValueError("Malformed coverage point")
            continue
        attrs = dict(field.split("\x02", 1) for field in match[1].split("\x01") if field)
        endpoint = ("/" + attrs.get("f", "").replace("\\", "/")).lower()
        if any(endpoint.endswith(suffix.lower()) for suffix in suffixes):
            points.append({"point": attrs, "hits": int(match[2])})
    if not points:
        raise ValueError("No coverage points matched the retained RTL source set")
    return points


def tally(points):
    by_kind = defaultdict(lambda: [0, 0])
    by_instance = defaultdict(lambda: defaultdict(lambda: [0, 0]))
    for row in points:
        point = row["point"]
        kind = point.get("t") or point.get("page", "unknown").removeprefix("v_coverage/")
        instance = point.get("h", "unknown")
        for counts in (by_kind[kind], by_instance[instance][kind]):
            counts[0] += row["hits"] > 0
            counts[1] += 1
    def format_counts(group):
        return {k: {"covered": a, "coverable": b, "percent": round(100*a/b, 2)}
                for k, (a, b) in sorted(group.items())}
    return {"metrics": format_counts(by_kind),
            "by_instance": {inst: format_counts(kinds) for inst, kinds in sorted(by_instance.items())}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", default="S2-B1-R0")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--tool-bin", type=Path,
                        default=Path.home() / "Tools/oss-cad-suite/bin")
    args = parser.parse_args()
    cfg = re.fullmatch(r"S([1-4])-B([01])-R([01])", args.profile)
    if not cfg or (cfg[1] == "1" and cfg[3] == "1"):
        parser.error("expected a legal S1–S4 profile, with a macro only in multi-cycle")
    budget_doc = json.loads((SIM/"env/resource_budget.json").read_text(encoding="utf-8"))
    if budget_doc["review"]["decision"] != "approved":
        parser.error("coverage pilot resource budget is unapproved")
    budget = budget_doc["limits"]
    work = args.out.resolve()
    work.parent.mkdir(parents=True, exist_ok=True)
    free_before = shutil.disk_usage(work.parent).free
    if free_before < budget["disk_stop_free_bytes"] + budget["expected_max_run_output_bytes"]:
        parser.error("free space is below the pilot budget")
    work.mkdir(exist_ok=False)
    bin_path = args.tool_bin.resolve()
    support = bin_path.parent / "share/verilator"
    include = support / "include"
    env = os.environ | {
        "PATH": os.pathsep.join([str(bin_path), str(bin_path.parent/"lib"), os.environ["PATH"]]),
        "VERILATOR_ROOT": str(support),
    }
    verilator = shutil.which("verilator_bin", path=env["PATH"])
    cpp = shutil.which("g++", path=env["PATH"])
    if not verilator or not cpp:
        parser.error("native Verilator and g++ must be installed")
    sources = INPUTS.read_text(encoding="utf-8").splitlines()
    runtime = [include/f"verilated{suffix}.cpp" for suffix in
               ("", "_timing", "_threads", "_cov", "_covergroup")]
    start = datetime.now(timezone.utc).isoformat()
    retained = []
    for source in sources + [INPUTS.relative_to(ROOT).as_posix(),
                             MAIN.relative_to(ROOT).as_posix(),
                             APB_CHECKER.relative_to(ROOT).as_posix(),
                             Path(__file__).resolve().relative_to(ROOT).as_posix()]:
        dest = work / "inputs" / source
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT/source, dest)
        retained.append({"path": source, "sha256": digest(dest)})
    record = {"profile": args.profile, "started_utc": start, "steps": [],
              "seed": None, "seed_policy": "existing deterministic directed bench",
              "inputs": retained,
              "external_runtime_sources": [{"path": str(p), "sha256": digest(p)} for p in runtime],
              "status": "failed"}
    summary = None
    try:
        run_step(work, "tool_version", [verilator, "--version"], env, 15, budget, record)
        generated = work/"obj_dir"
        run_step(work, "verilator", [
            verilator, "--cc", "--timing", "--top-module", "tb", "--Mdir", generated,
            "--coverage-line", "--coverage-expr", "--coverage-toggle", "--coverage-fsm",
            "-Wno-fatal", f"-GSCHEDULE={cfg[1]}", f"-GVIA_BIU={cfg[2]}", f"-GROM_SYNC={cfg[3]}",
            *(Path("inputs")/source for source in sources),
        ], env, 90, budget, record)
        binary = work/("sim.exe" if os.name == "nt" else "sim")
        run_step(work, "cxx", [
            cpp, "-std=c++20", "-O0", "-pthread", "-DVL_TIME_CONTEXT", "-DVM_TIMING=1",
            "-DVM_COVERAGE=1", "-I", include, "-I", include/"vltstd", "-I", generated,
            "-o", binary, *sorted(generated.glob("*.cpp")), work/"inputs"/MAIN.relative_to(ROOT),
            *runtime,
        ], env, 160, budget, record)
        run_step(work, "simulation", [binary], env, 60, budget, record)
        sim_log = (work/"simulation.log").read_text(encoding="utf-8", errors="replace")
        marker = f"HDS PASS schedule={cfg[1]} via_biu={cfg[2]} macro={cfg[3]} (14 cases)"
        if marker not in sim_log:
            raise RuntimeError("No matching HDS pass marker")
        run_step(work, "apb_checker", [
            sys.executable, work/"inputs"/APB_CHECKER.relative_to(ROOT),
            work/"apb_samples.csv", "--out", work/"apb_checks.json",
        ], env, 30, budget, record)
        points = read_points(work/"coverage.dat", sources[:3])
        save_json(work/"dut_points.json", points)
        summary = tally(points)
        save_json(work/"coverage_summary.json", summary)
        record["status"] = "passed"
    finally:
        save_json(work/"resource_usage.json", {
            "disk_free_before_bytes": free_before, "disk_free_after_bytes": shutil.disk_usage(work).free,
            "output_bytes": total_size(work), "measured_ram_status": "not_measured",
            "ram_reason": "Process-tree peak measurement is not implemented in this pilot runner",
            "waveform_status": "not_captured", "waveform_reason": "coverage instrumentation pilot",
        })
        record["outputs_sha256"] = {p.name: digest(p) for p in work.iterdir() if p.is_file()}
        save_json(work/"run_record.json", record)
    print(json.dumps(summary["metrics"], indent=2))


if __name__ == "__main__":
    main()
