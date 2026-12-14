#!/usr/bin/env python3
"""Propose only proof-supported line exclusions, without changing coverage."""

import argparse
import json
from pathlib import Path

from run_coverage_pilot import save_json


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campaign",type=Path)
    parser.add_argument("proof",type=Path)
    args=parser.parse_args()
    inference=read(args.proof/"proof_summary.json")
    grade=read(args.campaign/"coverage_closure.json")
    inventory=read(args.campaign/"inputs/configurable_cpu/sim/env/coverage_catalog.json")
    proof_passed=set(inference)==set(inventory["primary_profiles"]) and all(
        v=="pass" for v in inference.values())
    uncovered=[r["point"] for r in read(args.campaign/"merged_points.json") if r["hits"]==0]
    proofs={
        ("rtl/m_vlsit_mrv_cpu.sv","682"):(
            "The 2-bit core state enum explicitly covers all four encodings in the case table.",
            "Static exhaustive state-domain argument, RTL lines 168–173 and 669–682",True),
        ("rtl/m_vlsit_mrv_cpu.sv","917"):(
            "Every saved bus address is word-aligned. The local guard enumerates all four aligned low nibbles.",
            "p_word_request and p_apb_address",proof_passed),
        ("rtl/m_vlsit_mrv_cpu.sv","948"):(
            "The APB FSM resets to IDLE and does not enter its unused encoding.",
            "p_apb_state",proof_passed),
        ("rtl/csr/m_vlsit_csr_mrv_cpu.sv","385"):(
            "The captured CSR address is in 0x0/0x4/0x8/0xc, which the read mux enumerates.",
            "p_csr_address",proof_passed),
    }
    proposed=[]
    unresolved=[]
    for point in uncovered:
        if point["t"] not in ("line","branch"):
            continue
        key=(point["f"],point["l"])
        if point["t"]=="line" and key in proofs and proofs[key][2]:
            reason,evidence,_=proofs[key]
            proposed.append({"point":point,"reason":reason,"evidence":evidence,
                             "review":"pending","credited":False})
        else:
            unresolved.append(point)
    line=grade["code"]["metrics"]["line"]
    new_total=line["coverable"]-len(proposed)
    result={"raw_line":line,"all_profile_proofs_passed":proof_passed,"candidate_exclusions":proposed,
            "other_zero_hit_line_branch_points":unresolved,
            "projected_line_if_candidates_approved":{
                "covered":line["covered"],"coverable":new_total,
                "percent":round(100*line["covered"]/new_total,2)},
            "review":"pending; no change to raw or credited coverage"}
    save_json(args.campaign/"proposed_line_exclusions.json",result)
    print(json.dumps({"candidates":len(proposed),"proof_passed":proof_passed,
                      "projected_line":result["projected_line_if_candidates_approved"]},indent=2))


if __name__=="__main__":
    main()
