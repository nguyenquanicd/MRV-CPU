#!/usr/bin/env python3
"""Prove reset-reachable properties that support coverage-hole classification."""

from pathlib import Path
import argparse
import json
import shutil

from run_coverage_campaign import Campaign, PREFIX, ROOT, RTL


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--tool-bin",type=Path,default=Path.home()/"Tools/oss-cad-suite/bin")
    parser.add_argument("--only",help="Check one legal profile for tool bring-up")
    args=parser.parse_args()
    campaign=Campaign(args.out.resolve(),args.tool_bin.resolve())
    campaign.freeze()
    prop=PREFIX+"env/coverage_hole_properties.sv"
    shutil.copy2(ROOT/prop,campaign.input/prop)
    files=[campaign.input/path for path in RTL+[prop]]
    yosys=shutil.which("yosys",path=campaign.env["PATH"])
    if not yosys:
        raise FileNotFoundError("Yosys is required for reachability proof")
    bank=json.loads((campaign.input/PREFIX/"env/coverage_catalog.json").read_text())["primary_profiles"]
    profiles={args.only:bank[args.only]} if args.only else bank
    results={}
    for profile, params in profiles.items():
        work=campaign.root/profile
        work.mkdir()
        (work/"sources.f").write_text("".join(json.dumps(path.as_posix())+"\n" for path in files),encoding="utf-8")
        overrides=params | {"PARA_TIMER_W":3,"PARA_TIMER_DIV":2}
        param_args=" ".join(f"-G{k}={v}" for k,v in overrides.items())
        script=(f"read_slang --top m_vlsit_mrv_cpu {param_args} -f sources.f\n"
                "prep -top m_vlsit_mrv_cpu -flatten\n"
                "async2sync\n"
                "chformal -lower\n"
                "memory_map\n"
                "opt\n"
                "opt_clean\n"
                "sat -verify -seq 2 -tempinduct -maxsteps 4 -prove-asserts -set-at 1 i_rst_n_core 0\n")
        (work/"proof.ys").write_text(script,encoding="utf-8")
        try:
            campaign.execute(work,"proof",[yosys,"-Q","-T","-m","slang","-s",work/"proof.ys"],90)
            text=(work/"proof.log").read_text(encoding="utf-8",errors="replace")
            results[profile]="pass" if "Induction step proven" in text else "unconfirmed"
        except RuntimeError:
            results[profile]="fail_or_unsupported"
        print(f"{profile}: {results[profile]}",flush=True)
    (campaign.root/"proof_summary.json").write_text(json.dumps(results,indent=2)+"\n",encoding="utf-8")
    print(results)
    return not all(value=="pass" for value in results.values())


if __name__=="__main__":
    raise SystemExit(main())
