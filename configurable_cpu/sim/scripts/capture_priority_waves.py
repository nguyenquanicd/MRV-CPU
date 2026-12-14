#!/usr/bin/env python3
"""Retain ten scoped, edge-sampled VCDs from one serial M4 macro run."""

import argparse
import csv
import json
from pathlib import Path
import re
import shutil

from run_coverage_campaign import Campaign, PREFIX, ROOT, SOURCES, digest, save_json

WIDE = {"cycle":32,"trace_case":32,"pc":32,"instr":32,"paddr":32,"pwdata":32,
        "prdata":32,"cause":32,"epc":32,"irq":4,"pending":4,"strobes":4,"irq_depth":3}


def first(samples, predicate):
    return next(index for index,row in enumerate(samples) if predicate(row))


def windows(samples, log):
    trial = re.search(r"DV_BUS_BEGIN trial=2 edge=(\d+) waits=", log)
    if trial is None:
        raise ValueError("Wait-sweep trial marker absent")
    sweep=int(trial[1])
    return {
        "control_flow": (first(samples,lambda s:s["trace_case"]==2 and s["commit"]),5,22),
        "reset_collision": (first(samples,lambda s:not s["rst_n"] and s["psel"] and s["pready"]),10,8),
        "error_halt": (first(samples,lambda s:s["fault"]),12,15),
        "macro_irq": (first(samples,lambda s:s["last_req"] and s["irq_take"]),9,12),
        "nested_irq": (first(samples,lambda s:s["irq_depth"]==2 and s["pending"]&5==5),7,34),
        "timer_wfi": (first(samples,lambda s:s["timer_expired"]),12,18),
        "isa_faults": (first(samples,lambda s:s["exec_trap"]),7,9),
        "legal_bus_fuzz": (first(samples,lambda s:s["cycle"]>=sweep and s["psel"]),8,39),
        "configuration": (first(samples,lambda s:s["pc"]==0x1ffc and s["req"]),8,9),
        "reference_equivalence": (first(samples,lambda s:s["trace_case"]==14 and s["irq_take"]),12,13),
    }


def write_vcd(path, samples):
    names=[name for name in samples[0] if name!="time_ns"]
    ids={name:f"v{i}" for i,name in enumerate(names)}
    with path.open("x",encoding="utf-8") as out:
        out.write("$comment Actual sampled CLK-CORE rising-edge values; this trace has 10 ns resolution. $end\n"
                  "$timescale 1ns $end\n$scope module mrv_dv $end\n")
        for name in names:
            out.write(f"$var wire {WIDE.get(name,1)} {ids[name]} {name} $end\n")
        out.write("$upscope $end\n$enddefinitions $end\n")
        previous={}
        for row in samples:
            out.write(f"#{row['time_ns']}\n")
            for name in names:
                value=row[name]
                if previous.get(name)!=value:
                    if WIDE.get(name,1)==1:
                        out.write(f"{value}{ids[name]}\n")
                    else:
                        out.write(f"b{value:b} {ids[name]}\n")
                    previous[name]=value


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--campaign",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--tool-bin",type=Path,default=Path.home()/"Tools/oss-cad-suite/bin")
    args=parser.parse_args()
    original=args.campaign.resolve()
    if json.loads((original/"campaign_result.json").read_text())["status"]!="pass":
        raise ValueError("Wait for the serial campaign to finish before wave capture")
    c=Campaign(args.out.resolve(),args.tool_bin.resolve())
    c.freeze()
    retained=json.loads((original/"source_hashes.json").read_text())
    for name in SOURCES+[PREFIX+"env/campaign_checks.svh"]:
        if retained[name]!=digest(c.input/name):
            raise ValueError(f"Waveform replay source differs: {name}")
    props=PREFIX+"env/priority_wave_samples.sv"
    shutil.copy2(ROOT/props,c.input/props)
    save_json(c.root/"wave_sampler_source.json",{props:digest(c.input/props)})
    c.sources.append(c.input/props)
    c.runtime_dir.mkdir()
    runtime=json.loads((original/"runtime/source_hashes.json").read_text())
    if any(digest(Path(path))!=hashcode for path,hashcode in runtime.items()):
        raise ValueError("Tool runtime sources have changed")
    for path in sorted((original/"runtime").glob("*.o")):
        shutil.copy2(path,c.runtime_dir/path.name)
    c.objects=sorted(c.runtime_dir.glob("*.o"))
    if len(c.objects)!=5:
        raise ValueError("Missing matching runtime objects")
    c.case("S4-B1-R1",[11])
    run=c.root/"S4-B1-R1/seed-11"
    traces=c.root/"waves"
    traces.mkdir()
    index={}
    with (run/"priority_samples.csv").open() as f:
        samples=[{k:int(v) for k,v in row.items()} for row in csv.DictReader(f)]
    for name,(center,before,after) in windows(samples,(run/"simulation.log").read_text()).items():
        selected=samples[max(0,center-before):center+after+1]
        f=traces/(name+".vcd")
        write_vcd(f,selected)
        index[name]={"file":str(f.relative_to(c.root)),"sha256":digest(f),
                     "trigger_cycle":samples[center]["cycle"],
                     "first_ns":selected[0]["time_ns"],"last_ns":selected[-1]["time_ns"],
                     "source":"Sampled on CLK-CORE; sub-cycle timing unavailable",
                     "engineer_review":"pending"}
    save_json(c.root/"wave_index.json",index)
    print(f"Retained {len(index)} priority windows")


if __name__=="__main__":
    main()
