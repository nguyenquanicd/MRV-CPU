#!/usr/bin/env python3
"""Run the MRV-CPU coverage campaign in a serial, frozen-source workspace."""

import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

from run_coverage_pilot import ROOT, SIM, digest, read_points, save_json, tally, total_size

RTL = [str((SIM.parent / line).relative_to(ROOT)).replace("\\", "/")
       for line in (SIM.parent / "filelist.f").read_text().splitlines()
       if line.strip() and not line.startswith("//")]
SOURCES = RTL + ["configurable_cpu/sim/mrv_rom_model.sv", "configurable_cpu/sim/tb.sv",
                 "configurable_cpu/sim/env/apb_monitor.sv"]
PREFIX = "configurable_cpu/sim/"
INPUTS = SOURCES + [PREFIX + path for path in (
    "env/campaign_checks.svh", "env/coverage_main.cpp", "env/coverage_catalog.json",
    "env/resource_budget.json", "models/apb_checker.py", "models/isa_model.py",
    "models/scoreboard.py", "scripts/run_coverage_campaign.py", "scripts/run_coverage_pilot.py",
    "scripts/grade_coverage_campaign.py",
    "docs/00_plan/checkpoints.csv", "docs/00_plan/vplan.csv",
)] + ["docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md"]
TOP_SHA = "f4f5a172ab078fcee566da6b9089be6578453025162c54e081dcfaceb94ae01c"


def top_digest(path):
    """Identify the pinned RTL content across LF and CRLF checkouts."""
    return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def windows_memory(root):
    """Sample working sets from the process tree and available physical RAM."""
    from ctypes import wintypes as w

    class ProcessEntry(ctypes.Structure):
        _fields_ = [("size", w.DWORD), ("use", w.DWORD), ("pid", w.DWORD),
                    ("heap", ctypes.c_size_t), ("module", w.DWORD), ("threads", w.DWORD),
                    ("parent", w.DWORD), ("priority", w.LONG), ("flags", w.DWORD),
                    ("name", w.WCHAR * 260)]

    class ProcessMemory(ctypes.Structure):
        _fields_ = [("size", w.DWORD), ("faults", w.DWORD)] + [
            (n, ctypes.c_size_t) for n in ("peak_working", "working", "qpaged_peak",
                                          "qpaged", "qnonpaged_peak", "qnonpaged",
                                          "pagefile", "pagefile_peak")]

    class MemoryStatus(ctypes.Structure):
        _fields_ = [("size", w.DWORD), ("load", w.DWORD)] + [
            (n, ctypes.c_uint64) for n in ("total", "available", "page_total",
                                          "page_available", "vtotal", "vavailable", "extended")]

    kernel = ctypes.windll.kernel32
    first = kernel.Process32FirstW
    next_entry = kernel.Process32NextW
    kernel.CreateToolhelp32Snapshot.restype = w.HANDLE
    kernel.OpenProcess.restype = w.HANDLE
    kernel.CloseHandle.argtypes = [w.HANDLE]
    first.argtypes = next_entry.argtypes = [w.HANDLE, ctypes.POINTER(ProcessEntry)]
    get_memory = ctypes.windll.psapi.GetProcessMemoryInfo
    get_memory.argtypes = [w.HANDLE, ctypes.POINTER(ProcessMemory), w.DWORD]
    snapshot = kernel.CreateToolhelp32Snapshot(2, 0)
    entries = {}
    if snapshot not in (None, ctypes.c_void_p(-1).value):
        ent = ProcessEntry()
        ent.size = ctypes.sizeof(ent)
        ok = first(snapshot, ctypes.byref(ent))
        while ok:
            entries[ent.pid] = ent.parent
            ok = next_entry(snapshot, ctypes.byref(ent))
        kernel.CloseHandle(snapshot)
    pids = {root}
    while True:
        children = {pid for pid, parent in entries.items() if parent in pids} - pids
        if not children:
            break
        pids |= children
    resident, measured = 0, 0
    for pid in pids:
        handle = kernel.OpenProcess(0x410, False, pid)
        if handle:
            mem = ProcessMemory()
            mem.size = ctypes.sizeof(mem)
            if get_memory(handle, ctypes.byref(mem), mem.size):
                resident += mem.working
                measured += 1
            kernel.CloseHandle(handle)
    ms = MemoryStatus()
    ms.size = ctypes.sizeof(ms)
    free = ms.available if kernel.GlobalMemoryStatusEx(ctypes.byref(ms)) else None
    return resident if measured else None, free


class Campaign:
    def __init__(self, folder, tools):
        self.root = folder
        self.input = folder/"inputs"
        self.root.parent.mkdir(parents=True, exist_ok=True)
        approved = json.loads((SIM/"env/resource_budget.json").read_text(encoding="utf-8"))["campaign"]
        if approved["decision"] != "approved" or approved["max_concurrent_jobs"] != 1:
            raise ValueError("A reviewed serial campaign budget is required")
        self.max_output, self.min_free = approved["max_output_bytes"], approved["disk_stop_free_bytes"]
        self.min_ram = approved["reserved_host_ram_bytes"]
        self.env = os.environ | {
            "PATH": os.pathsep.join([str(tools), str(tools.parent/"lib"), os.environ["PATH"]]),
            "VERILATOR_ROOT": str(tools.parent/"share/verilator"),
        }
        self.include = tools.parent/"share/verilator/include"
        self.verilator = shutil.which("verilator_bin", path=self.env["PATH"])
        self.cpp = shutil.which("g++", path=self.env["PATH"])
        self.objects = []
        if not self.verilator or not self.cpp:
            raise FileNotFoundError("Native Verilator or g++ is missing")
        self.sources = [self.input/path for path in SOURCES]
        self.steps = []
        self.runtime_dir = self.root/"runtime"
        self.flags = ["-std=c++20", "-O0", "-pthread", "-DVL_TIME_CONTEXT", "-DVM_TIMING=1",
                      "-DVM_COVERAGE=1", "--param", "ggc-min-expand=10",
                      "--param", "ggc-min-heapsize=32768", "-I", self.include,
                      "-I", self.include/"vltstd"]

    def freeze(self):
        if top_digest(ROOT/RTL[-1]) != TOP_SHA:
            raise RuntimeError("Frozen CPU source SHA-256 changed")
        self.root.mkdir(exist_ok=False)
        retained = {}
        for relative in INPUTS:
            dest = self.input/relative
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT/relative, dest)
            retained[relative] = digest(dest)
        save_json(self.root/"source_hashes.json", retained)

    def resume(self):
        retained=json.loads((self.root/"source_hashes.json").read_text())
        for relative, sha in retained.items():
            if digest(self.input/relative)!=sha:
                raise ValueError(f"Retained source changed: {relative}")
        if top_digest(self.input/RTL[-1]) != TOP_SHA or top_digest(ROOT/RTL[-1]) != TOP_SHA:
            raise ValueError("Frozen CPU source changed")
        self.steps=json.loads((self.root/"steps.json").read_text())
        self.objects=sorted(self.runtime_dir.glob("*.o"))
        if len(self.objects)!=5:
            raise ValueError("Missing runtime objects in the resumed campaign")

    def execute(self, work, label, argv, timeout, expected=0):
        free = shutil.disk_usage(self.root).free
        if free < self.min_free or total_size(self.root) >= self.max_output:
            raise RuntimeError("Campaign disk budget exhausted")
        argv = [str(arg) for arg in argv]
        if os.name=="nt":
            margin=(512 if label in ("link","runtime") else 48)*2**20
            deadline=time.monotonic()+120
            while time.monotonic()<deadline:
                _, available=windows_memory(os.getpid())
                if available is None or available>=self.min_ram+margin:
                    break
                time.sleep(5)
            else:
                raise RuntimeError("Host RAM did not recover to the approved reserve plus compile headroom")
        log_path=work/(label+".log")
        if log_path.exists():
            retry=len(list(work.glob(f"{label}.retry-*.log")))+1
            log_path=work/f"{label}.retry-{retry}.log"
        step = {"label": label, "argv": argv, "cwd": str(work), "timeout_s": timeout,
                "log":str(log_path),
                "free_disk_before_bytes": free, "sampled_peak_working_set_bytes": None,
                "lowest_sampled_host_available_ram_bytes": None}
        self.steps.append(step)
        start = time.monotonic()
        with log_path.open("xb") as log:
            with subprocess.Popen(argv, cwd=work, env=self.env, stdout=log, stderr=subprocess.STDOUT) as proc:
                while proc.poll() is None:
                    resident, available = windows_memory(proc.pid) if os.name=="nt" else (None,None)
                    if resident is not None:
                        step["sampled_peak_working_set_bytes"] = max(
                            resident, step["sampled_peak_working_set_bytes"] or 0)
                    if available is not None:
                        step["lowest_sampled_host_available_ram_bytes"] = min(
                            available, step["lowest_sampled_host_available_ram_bytes"] or available)
                    if proc.poll() is not None:
                        break
                    elapsed = time.monotonic()-start
                    try:
                        over_disk = total_size(self.root) >= self.max_output
                    except FileNotFoundError:
                        over_disk = False
                    if elapsed > timeout or over_disk or shutil.disk_usage(self.root).free < self.min_free:
                        step["stop_reason"] = "timeout" if elapsed > timeout else "disk budget"
                    elif available is not None and available < self.min_ram:
                        step["stop_reason"] = "host RAM reserve"
                    if "stop_reason" in step:
                        if os.name=="nt":
                            subprocess.run(["taskkill","/pid",str(proc.pid),"/t","/f"],
                                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                        if proc.poll() is None:
                            proc.kill()
                        break
                    try:
                        proc.wait(timeout=1)
                    except subprocess.TimeoutExpired:
                        pass
        step.update(exit_code=proc.returncode, elapsed_s=round(time.monotonic()-start,3),
                    free_disk_after_bytes=shutil.disk_usage(self.root).free)
        save_json(self.root/"steps.json", self.steps)
        if proc.returncode != expected or "stop_reason" in step:
            raise RuntimeError(f"{label} exited {proc.returncode}, expected {expected}: {log_path}")

    def build_runtime(self):
        self.runtime_dir.mkdir()
        self.execute(self.runtime_dir,"version",[self.verilator,"--version"],15)
        names = ["verilated"+tag for tag in ("","_timing","_threads","_cov","_covergroup")]
        runtime = [self.include/(name+".cpp") for name in names]
        save_json(self.runtime_dir/"source_hashes.json",{str(p):digest(p) for p in runtime})
        self.execute(self.runtime_dir, "runtime", [self.cpp,*self.flags,"-c",*runtime], 160)
        self.objects = [self.runtime_dir/(name+".o") for name in names]

    def case(self, profile, seeds, timer=None):
        label = profile if timer is None else f"timer-W{timer[0]}-D{timer[1]}"
        case = self.root/label
        ready=[seed for seed in seeds if (case/f"seed-{seed}/run_result.json").is_file()]
        if len(ready)==len(seeds):
            print(f"{label}: retained PASS {len(seeds)} seed(s)",flush=True)
            return
        case.mkdir(exist_ok=True)
        stage, route, rom = profile[1],profile[4],profile[7]
        parameters=[f"-GSCHEDULE={stage}",f"-GVIA_BIU={route}",f"-GROM_SYNC={rom}"]
        if timer:
            parameters += [f"-GTIMER_WIDTH={timer[0]}",f"-GTIMER_DIV={timer[1]}"]
        generated=case/"obj_dir"
        binary=case/("sim.exe" if os.name=="nt" else "sim")
        if not ready:
            self.execute(case,"verilator",[
                self.verilator,"--cc","--timing","--top-module","tb","--Mdir",generated,
                "--coverage-line","--coverage-branch","--coverage-expr","--coverage-toggle","--coverage-fsm",
                "-Wno-fatal","-DMRV_DV_CAMPAIGN","-I"+str(self.input/PREFIX/"env"),
                *parameters,*self.sources],90)
            self.execute(case,"link",[
                self.cpp,*self.flags,"-I",generated,"-o",binary,*sorted(generated.glob("*.cpp")),
                self.input/PREFIX/"env/coverage_main.cpp",*self.objects],300)
        for seed in seeds:
            if seed in ready:
                continue
            run=case/f"seed-{seed}"
            if run.exists():
                # Retain a failed attempt untouched. All paths are children of case.
                attempt=len(list(case.glob(f"seed-{seed}.failed-*")))+1
                run.rename(run.with_name(f"seed-{seed}.failed-{attempt}"))
            run.mkdir()
            self.execute(run,"simulation",[binary,f"+dv_seed={seed}",
                                            *(["+timer_boundary"] if timer else [])],60)
            log=(run/"simulation.log").read_text(encoding="utf-8",errors="replace")
            marker=(f"DV TIMER PASS W={timer[0]} DIV={timer[1]}" if timer else
                    f"HDS PASS schedule={stage} via_biu={route} macro={rom} (14 cases)")
            if marker not in log:
                raise RuntimeError(f"Completion marker missing: {run}")
            self.execute(run,"apb_checker",[sys.executable,self.input/PREFIX/"models/apb_checker.py",
                                            run/"apb_samples.csv","--out",run/"apb_checks.json"],30)
            points=read_points(run/"coverage.dat",RTL)
            save_json(run/"dut_points.json",points)
            save_json(run/"coverage_summary.json",tally(points))
            save_json(run/"run_result.json",{"profile":profile,"timer":timer,"seed":seed,"status":"pass",
                     "files":{p.name:digest(p) for p in run.iterdir() if p.is_file()}})
        print(f"{label}: PASS {len(seeds)} seed(s)",flush=True)

    def reject(self):
        tests = {
            "single_macro_direct": (["PARA_MULTI_CYCLE=0","PARA_ROM_SYNC=1","PARA_FETCH_VIA_BIU=0"],"invalid_schedule"),
            "single_macro_biu": (["PARA_MULTI_CYCLE=0","PARA_ROM_SYNC=1","PARA_FETCH_VIA_BIU=1"],"invalid_schedule"),
            "m1": (["PARA_MULTI_CYCLE=1","PARA_MULTI_CYCLES=1"],"invalid_schedule"),
            "m5": (["PARA_MULTI_CYCLE=1","PARA_MULTI_CYCLES=5"],"invalid_schedule"),
            "timer_width_zero": (["PARA_TIMER_W=0"],"invalid_irq_or_timer"),
            "timer_div_zero": (["PARA_TIMER_DIV=0"],"invalid_irq_or_timer"),
        }
        result={}
        for name,(params,marker) in tests.items():
            work=self.root/"illegal"/name
            work.mkdir(parents=True)
            slang=shutil.which("slang",path=self.env["PATH"])
            if not slang:
                raise FileNotFoundError("slang is required for invalid configuration checks")
            self.execute(work,"elaboration",[slang,"--top","m_vlsit_mrv_cpu",
                                            *[f"-G{p}" for p in params],*self.sources[:3]],30,expected=1)
            if marker not in (work/"elaboration.log").read_text(encoding="utf-8",errors="replace"):
                raise RuntimeError(f"Elaboration did not reject {name} for the intended reason")
            result[name]="rejected_as_expected"
        save_json(self.root/"illegal_results.json",result)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--tool-bin",type=Path,default=Path.home()/"Tools/oss-cad-suite/bin")
    parser.add_argument("--only",choices=("S1-B1-R0","S2-B1-R1","S4-B1-R1"))
    parser.add_argument("--seed",type=int,default=11)
    parser.add_argument("--no-timer",action="store_true")
    parser.add_argument("--resume",action="store_true")
    opts=parser.parse_args()
    campaign=Campaign(opts.out.resolve(),opts.tool_bin.resolve())
    if opts.resume:
        campaign.resume()
        name=campaign.root/f"resume_runner_{len(campaign.steps)}.py"
        shutil.copy2(Path(__file__).resolve(),name)
    else:
        campaign.freeze()
    catalog=json.loads((campaign.input/PREFIX/"env/coverage_catalog.json").read_text(encoding="utf-8"))
    status="failed"
    try:
        if not opts.resume:
            campaign.build_runtime()
        if opts.only:
            campaign.case(opts.only,[opts.seed])
        else:
            if not (campaign.root/"illegal_results.json").exists():
                campaign.reject()
            for profile in catalog["primary_profiles"]:
                campaign.case(profile,[11,29,73])
            if not opts.no_timer:
                for width in (1,20,32):
                    for div in (1,800):
                        campaign.case("S2-B1-R0",[11],timer=(width,div))
        status="pass"
    finally:
        save_json(campaign.root/"campaign_result.json",{"status":status,"serial_jobs":1,
                  "out_bytes":total_size(campaign.root),"latest_rtl_sha256":top_digest(ROOT/RTL[-1]),
                  "steps":len(campaign.steps),"run_results":len(list(campaign.root.rglob("run_result.json")))})


if __name__=="__main__":
    main()
