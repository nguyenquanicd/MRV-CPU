#!/usr/bin/env python3
"""Grade MRV-CPU campaign traces and merge raw Verilator points."""

import argparse
from collections import defaultdict
import csv
import json
from pathlib import Path
import re
import shutil
import sys

from run_coverage_pilot import digest, save_json, tally

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"models"))
from isa_model import CPU, ENCODINGS, decode
from apb_checker import load_samples

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"tests"))
from qualify_pilot_trace import qualify


def i_type(imm, rs, f3, rd, opcode=0x13):
    return ((imm & 0xfff) << 20) | (rs << 15) | (f3 << 12) | (rd << 7) | opcode


def b_type(f3, rs1, rs2, offset):
    imm = offset & 0x1fff
    return ((imm>>12)<<31) | (((imm>>5)&63)<<25) | (rs2<<20) | (rs1<<15) | (f3<<12) | (((imm>>1)&15)<<8) | (((imm>>11)&1)<<7) | 0x63


def csr(f3, rd, addr, rs):
    return i_type(addr,rs,f3,rd,0x73)


# ROM inputs for the T02 architectural comparison and T14 interrupt comparison.
# Values are scenario inputs, not expected observations derived from DUT traces.
MIX = {
    0x1000:i_type(7,0,0,1), 0x1004:i_type(0x285,1,1,2),
    0x1008:i_type(0x481,2,1,3), 0x100c:i_type(0x485,3,5,4),
    0x1010:0x200002b7, 0x1014:0x0032a023, 0x1018:i_type(0,5,2,6,3),
    0x101c:b_type(0,6,3,8), 0x1024:b_type(1,6,0,8), 0x102c:0x008003ef,
    0x1034:i_type(13,7,0,8,0x67), 0x103c:csr(1,9,0x340,6),
    0x1040:csr(2,10,0x340,4), 0x1044:csr(3,11,0x340,4),
    0x1048:csr(2,12,0x340,0), 0x104c:b_type(1,6,3,2), 0x1050:0x10500073,
}
VECTOR = {
    0x1000:0x000011b7, 0x1004:i_type(-3,3,0,3), 0x1008:csr(1,0,0x305,3),
    0x100c:0x00010237, 0x1010:csr(1,0,0x304,4), 0x1014:i_type(8,0,0,2),
    0x1018:csr(2,0,0x300,2), 0x101c:0x10500073, 0x1020:i_type(1,7,0,8),
    0x103c:i_type(42,0,0,7), 0x1040:0x30200073,
}


def predicted(case):
    cpu = CPU()
    image = MIX if case==2 else VECTOR
    expected = []
    memory = {}
    while True:
        if case==14 and cpu.parked:
            result=cpu.admit_irq(16)
            expected.append((result,None))
        word = image[cpu.pc]
        is_load=decode(word)=="LW"
        effect=cpu.step(word,apb_read=memory.get(0x20000000) if is_load else None)
        if effect.bus_command and effect.bus_command[0]:
            memory[effect.bus_command[1]]=effect.bus_command[2]
        expected.append((effect,word))
        if (case==2 and cpu.parked) or (case==14 and cpu.pc==0x1024):
            return expected
        if len(expected)>32:
            raise ValueError("Predictor failed to reach the prescribed endpoint")


def grade_architecture(folder, latency):
    groups=defaultdict(list)
    hex_fields={"pc","word","data","next_pc","cause"}
    with (folder/"architecture.csv").open() as f:
        for raw in csv.DictReader(f):
            row={k:int(v,16 if k in hex_fields else 10) for k,v in raw.items()}
            groups[row["case_id"]].append(row)
    if set(groups)!={2,14}:
        raise ValueError(f"Required architectural streams absent: {folder}")
    recognized=set()
    for case, observed in groups.items():
        expected=predicted(case)
        if len(expected)!=len(observed):
            raise ValueError(f"T{case:02}: architectural event count expected {len(expected)} got {len(observed)}: {folder}")
        last=None
        for index,((effect,word),row) in enumerate(zip(expected,observed)):
            irq = effect.operation=="IRQ"
            if irq:
                actual=(row["pc"],row["next_pc"],row["kind"],row["write"],row["cause"])
                wanted=(effect.pc,effect.next_pc,1,0,effect.trap_cause)
            else:
                actual=(row["pc"],row["next_pc"],row["kind"],row["word"],
                        (row["rd"],row["data"]) if row["write"] else None)
                wanted=(effect.pc,effect.next_pc,0,word,effect.register_write)
                recognized.add(effect.operation)
            if actual!=wanted:
                raise ValueError(f"T{case:02} event {index} expected {wanted}, got {actual}: {folder}")
            if last is not None and not irq:
                expected_gap=latency+(5 if effect.bus_command else 0)
                if row["edge"]-last!=expected_gap:
                    raise ValueError(f"T{case:02} event {index}: latency {row['edge']-last} != {expected_gap}: {folder}")
            last=row["edge"]
    if recognized!={name for name,*_ in ENCODINGS}:
        raise ValueError(f"ISA coverage missing: {set(name for name,*_ in ENCODINGS)-recognized}")
    return {"architectural_events": sum(map(len,groups.values())),
            "encodings":sorted(recognized),"check_ids":[
                "chk_control_flow_alu_signature",
                "chk_reference_equivalence_all_opcodes","chk_reference_equivalence_arch_stream",
                "chk_reference_equivalence_profile_cycles","chk_reference_equivalence_route_stream"]}


def grade_bus(folder, log):
    begin={int(t):(int(n),int(w)) for t,n,w in re.findall(r"DV_BUS_BEGIN trial=(\d+) edge=(\d+) waits=(\d+)",log)}
    end={int(t):int(n) for t,n in re.findall(r"DV_BUS_END trial=(\d+) edge=(\d+)",log)}
    rec=json.loads((folder/"apb_checks.json").read_text())
    if set(begin)!=set(end) or set(begin)!={0,1,2} or rec["errors"]:
        raise ValueError(f"Missing sweep window or APB checker errors: {folder}")
    for t,(start,waits) in begin.items():
        events=[(a["address"],a["write"],a["data"],a["wait_cycles"],a["error"])
                for a in rec["transfers"] if start<=a["sample"]<end[t]]
        want=[(0x20000000,write,77+t,waits,False) for write in (True,False)]
        if events!=want:
            raise ValueError(f"APB trial {t} expected {want}, got {events}: {folder}")
    return {"waits":[v[1] for v in begin.values()],"check_ids":[
        "chk_legal_bus_fuzz_setup_before_access","chk_legal_bus_fuzz_stable_wait",
        "chk_legal_bus_fuzz_response_order","chk_legal_bus_fuzz_returned_data"]}


def merge_points(group):
    merged={}
    for path in group:
        data=json.loads(path.read_text())
        for row in data:
            pt=dict(row["point"])
            pt["f"]=pt["f"].replace("\\","/").split("configurable_cpu/",1)[-1]
            # page contains the elaborated module specialization. Preserve
            # identity by source location/span, operator, metric and hierarchy.
            if pt.get("t") in ("line","branch"):
                pt.pop("page",None)
            key=tuple(sorted(pt.items()))
            if key not in merged:
                merged[key]={"point":pt,"hits":0,"observations":0}
            merged[key]["hits"] += row["hits"]
            merged[key]["observations"] += 1
    return list(merged.values())


def verdict(covered,total):
    return total>0 and 100*covered>=95*total


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run",type=Path)
    args=parser.parse_args()
    run=args.run
    catalog=json.loads((run/"inputs/configurable_cpu/sim/env/coverage_catalog.json").read_text())
    profiles=catalog["primary_profiles"]
    completion=json.loads((run/"campaign_result.json").read_text())
    if completion["status"]!="pass":
        raise ValueError("Campaign failed or stopped; no complete campaign verdict")
    source_hashes=json.loads((run/"source_hashes.json").read_text())
    for source, sha in source_hashes.items():
        if digest(run/"inputs"/source)!=sha:
            raise ValueError(f"Campaign input hash mismatch: {source}")
    sim=Path(__file__).resolve().parents[1]
    for file in ("models/isa_model.py","models/apb_checker.py","models/scoreboard.py"):
        if digest(sim/file)!=source_hashes["configurable_cpu/sim/"+file]:
            raise ValueError(f"Grader model differs from frozen source: {file}")
    illegal=json.loads((run/"illegal_results.json").read_text())
    global_checks=set()
    if all(illegal.get(x)=="rejected_as_expected" for x in ("single_macro_direct","single_macro_biu")):
        global_checks.add("chk_configuration_reject_single_macro")
    if all(illegal.get(x)=="rejected_as_expected" for x in ("m1","m5")):
        global_checks.add("chk_configuration_reject_bad_cycles")
    if all(illegal.get(x)=="rejected_as_expected" for x in ("timer_width_zero","timer_div_zero")):
        global_checks.add("chk_configuration_reject_bad_timer")

    evidence={}
    all_points=[]
    by_profile={}
    for profile in profiles:
        observed={}
        points=[]
        for seed in (11,29,73):
            folder=run/profile/f"seed-{seed}"
            rec=json.loads((folder/"run_result.json").read_text())
            if rec["status"]!="pass":
                raise ValueError(f"Incomplete simulation: {folder}")
            for artifact, sha in rec["files"].items():
                if digest(folder/artifact)!=sha:
                    raise ValueError(f"Run artifact hash mismatch: {folder/artifact}")
            log=(folder/"simulation.log").read_text()
            check_ids=set(re.findall(r"^DV_CHECK (chk_\w+)$",log,re.M))
            arch=grade_architecture(folder,int(profile[1])+int(profile[-1]))
            bus=grade_bus(folder,log)
            projection=qualify(list(load_samples(folder/"apb_samples.csv")))
            if projection["mismatches"] or projection["matches"]!=3:
                raise ValueError(f"Independent APB program projection failed: {folder}")
            bus["check_ids"].append("chk_control_flow_ordered_io")
            bus["projected_transfers"]=projection["matches"]
            check_ids.update(arch["check_ids"]+bus["check_ids"])
            observed[str(seed)]={"checks":sorted(check_ids),"oracle":arch,"bus":bus}
            points.append(folder/"dut_points.json")
        evidence[profile]=observed
        all_points.extend(points)
        by_profile[profile]=tally(merge_points(points))
    bins=[]
    for record in catalog["bins"]:
        applies=[p for p in profiles if not (
            (record["test"]=="macro_irq" or record["id"]=="bin_reset_collision_req_rom_002") and p[-1]!="1")]
        missing={}
        for profile in applies:
            # Every run is checked by the simulator and independent oracles.
            # Count scoped bin credit only when every required check is present in a passing seed.
            seen_in_seed=[set(row["checks"])|global_checks for row in evidence[profile].values()]
            wanted=set(record["check_ids"])
            if not any(not(wanted-activity) for activity in seen_in_seed):
                union=set().union(*seen_in_seed)
                missing[profile]=sorted(wanted-union) or ["checks did not pass together in a seed"]
        bins.append({**record,"credited":not missing,"missing":missing})

    timer_paths=sorted(run.glob("timer-W*-D*/seed-11/run_result.json"))
    timer_ok=len(timer_paths)==6 and all(json.loads(path.read_text())["status"]=="pass" for path in timer_paths)
    if not timer_ok:
        for item in bins:
            if item["requirement"]=="REQ-TMR-001":
                item["credited"]=False
                item["missing"]["timer_boundary_profiles"]=["all six width/divider variants must pass"]
    covered=sum(row["credited"] for row in bins)
    metrics=tally(merge_points(all_points))
    for key in ("line","branch"):
        data=metrics["metrics"][key]
        data["target_met"]=verdict(data["covered"],data["coverable"])
    functional={"covered":covered,"coverable":len(bins),"percent":round(100*covered/len(bins),2),
                "target_met":verdict(covered,len(bins))}
    mandatory_misses=[b["id"] for b in bins if not b["credited"] and
                      b["test"] in ("reset_collision","error_halt","nested_irq","macro_irq")]
    save_json(run/"checked_bins.json",bins)
    save_json(run/"checkpoint_receipts.json",evidence)
    save_json(run/"merged_points.json",merge_points(all_points))
    summary={"functional":functional,"code":metrics,"per_profile":by_profile,
             "profiles":len(profiles),"primary_runs":sum(map(len,evidence.values())),
             "timer_boundaries":len(timer_paths),"mandatory_misses":mandatory_misses,
             "exclusions":[]}
    save_json(run/"coverage_closure.json",summary)
    qualifier_paths=("scripts/grade_coverage_campaign.py","scripts/run_coverage_pilot.py",
                     "tests/qualify_pilot_trace.py","models/isa_model.py",
                     "models/apb_checker.py","models/scoreboard.py")
    for name in qualifier_paths:
        path=run/"grading_sources"/"configurable_cpu/sim"/name
        path.parent.mkdir(parents=True,exist_ok=True)
        if path.exists() and digest(path)!=digest(sim/name):
            raise ValueError(f"Grader source revision changed after retention: {name}")
        if not path.exists():
            shutil.copy2(sim/name,path)
    save_json(run/"grading_sources_sha256.json",{name:digest(sim/name) for name in qualifier_paths})
    print(json.dumps({k:v for k,v in summary.items() if k not in ("per_profile","code")},indent=2))
    print(json.dumps(metrics["metrics"],indent=2))
    return not (functional["target_met"] and all(metrics["metrics"][k]["target_met"]
                for k in ("line","branch")) and not mandatory_misses)


if __name__=="__main__":
    raise SystemExit(main())
