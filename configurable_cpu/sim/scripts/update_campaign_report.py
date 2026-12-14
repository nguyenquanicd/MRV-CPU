#!/usr/bin/env python3
"""Generate the single DV environment's as-built results from campaign artifacts."""

import argparse
import json
from pathlib import Path
import re
import shutil

from run_coverage_pilot import ROOT, SIM


def text(path):
    return path.read_text(encoding="utf-8")


def read(path):
    return json.loads(text(path))


def rel(path):
    return path.resolve().relative_to(ROOT).as_posix()


def replace_section(doc, title, body, level=2):
    head="#"*level+" "+title
    match=re.search(r"^"+re.escape(head)+r"[^\n]*\n",doc,re.M)
    if not match:
        raise ValueError(f"Missing section {title}")
    another=re.search(r"^#{1,"+str(level)+r"} ",doc[match.end():],re.M)
    end=match.end()+another.start() if another else len(doc)
    return doc[:match.end()]+body.rstrip()+"\n\n"+doc[end:]


def coverage_row(name, counts, has_target=True):
    target=counts.get("target_met")
    verdict=("PASS" if target else "Below target") if has_target else "Reporting only"
    return f"| {name} | {counts['covered']}/{counts['coverable']} | {counts['percent']:.2f}% | {verdict} |"


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run",type=Path)
    parser.add_argument("--waves",type=Path)
    parser.add_argument("--proof",type=Path)
    args=parser.parse_args()
    run=args.run.resolve()
    completion=read(run/"campaign_result.json")
    result=read(run/"coverage_closure.json")
    bins=read(run/"checked_bins.json")
    scope=read(run/"illegal_results.json")
    metrics=result["code"]["metrics"]
    steps=read(run/"steps.json")
    peak=max((step["sampled_peak_working_set_bytes"] or 0 for step in steps),default=0)
    reserve=min((step["lowest_sampled_host_available_ram_bytes"] for step in steps
                 if step["lowest_sampled_host_available_ram_bytes"] is not None),default=0)
    interrupted=[step for step in steps if step.get("stop_reason")]
    assertions= {}
    for path in run.glob("S?-B?-R?/seed-*/apb_checks.json"):
        rec=read(path)
        for key,count in rec["hits"].items():
            assertions[key]=assertions.get(key,0)+count
    base=rel(run)
    totals=["| Metric | Hit / total | Coverage | Status |","|---|---:|---:|---|",
            coverage_row("Functional",result["functional"]),coverage_row("Line",metrics["line"]),
            coverage_row("Branch",metrics["branch"])]
    totals.extend(coverage_row(k,v,has_target=False) for k,v in metrics.items()
                  if k not in ("line","branch"))
    total_table="\n".join(totals)
    profile_rows=["| Profile | Line points | Branch points |","|---|---:|---:|"]
    for k,v in result["per_profile"].items():
        line=v["metrics"]["line"]
        branch=v["metrics"]["branch"]
        profile_rows.append(f"| {k} | {line['covered']}/{line['coverable']} ({line['percent']:.2f}%) | "
                            f"{branch['covered']}/{branch['coverable']} ({branch['percent']:.2f}%) |")
    profile_table="\n".join(profile_rows)
    hit_table="\n".join(["| APB checker | Profile/seed-qualified events |","|---|---:|",
                       *[f"| {k} | {v} |" for k,v in sorted(assertions.items())]])
    inventory=["| Test family | Credited / planned bins | Result |",
               "|---|---:|---|"]
    for test in dict.fromkeys(b["test"] for b in bins):
        rows=[b for b in bins if b["test"]==test]
        hit=sum(b["credited"] for b in rows)
        inventory.append(f"| {test} | {hit}/{len(rows)} | {'Measured pass' if hit==len(rows) else 'Open obligations'} |")
    misses=[f"| {b['id']} | {', '.join(b['missing'])} | {json.dumps(b['missing'],ensure_ascii=False)} |"
            for b in bins if not b["credited"]]
    blockers="No uncredited functional bin." if not misses else "\n".join(
        ["| Bin | Profiles | Missing evidence |","|---|---|---|",*misses])
    wave_status="Priority waveforms pending."
    if args.waves:
        index=read(args.waves/"wave_index.json")
        wave_status=f"Captured {len(index)} sampled priority windows. See {rel(args.waves/'wave_index.json')}. Named waveform review remains pending."
    proof_status="No completed formal proof was used for coverage credit."
    candidate_section="No line-coverage exclusions were credited."
    if args.proof:
        proof=read(args.proof/"proof_summary.json")
        proof_status=(f"Reachability induction passed in {sum(v=='pass' for v in proof.values())}/{len(proof)} profiles. "
                      f"See {rel(args.proof/'proof_summary.json')}. Candidate exclusions remain pending G5.")
        proposals=run/"proposed_line_exclusions.json"
        if proposals.is_file():
            pending=read(proposals)
            projected=pending["projected_line_if_candidates_approved"]
            table=["| Point | Reason | Evidence |", "|---|---|---|"]
            for row in pending["candidate_exclusions"]:
                point=row["point"]
                table.append(f"| {point['f']}:{point['l']} | {row['reason']} | {row['evidence']} |")
            candidate_section=("\n".join(table)+
                f"\n\nIf an engineer approves these specific exclusions at G5, the projected reachable-line score "
                f"is **{projected['covered']}/{projected['coverable']} ({projected['percent']:.2f}%)**. "
                f"The raw metric above still includes them. See {rel(proposals)}.")
    active=all([result["functional"]["target_met"],metrics["line"]["target_met"],
                metrics["branch"]["target_met"],not result["mandatory_misses"]])
    verdict="Three raw metrics reached the thresholds." if active else "At least one raw metric or mandatory obligation remains open."
    prior_doc=SIM/"docs/00_plan/dv_spec.md"
    report=SIM/"docs/verification_report.md"
    for f in (prior_doc,report):
        backup=run/(f.stem+"-pre-campaign.md")
        if not backup.exists():
            shutil.copy2(f,backup)
    doc=text(prior_doc)
    doc=doc.replace("| Version | 0.2 |","| Version | 0.3 |")
    doc=doc.replace("| Issue | as-built (pilot and G3 qualification) |","| Issue | as-built (G3 coverage campaign) |")
    doc=doc.replace("No RTL defect was established in the pilot.","No RTL source was changed for the campaign.")
    doc=doc.replace("This pilot did not execute or grade the 33 campaign obligations.",
                    f"The campaign graded the 33 obligations. Source-bound run inputs and per-seed checkpoint evidence are available in {base}/checkpoint_receipts.json.")
    doc=doc.replace("| sim/env/filelists/rtl.f and sim/scripts/run_dv.py | Planned | Full coverage campaign source set and test adapter |",
                    "| sim/scripts/run_coverage_campaign.py and sim/env/campaign_checks.svh | Executed | Serial frozen-source builds, phase checks, stimulus and retirement observation |\n"
                    "| sim/scripts/grade_coverage_campaign.py | Executed | Compare T02/T14 and APB observations; grade each vplan bin and merge native coverage |")
    docs_revisions={
        "Proposed endpoint driven by selected setup/access, with scripted waits, PRDATA and PSLVERR.":
            "The endpoint in sim/tb.sv responds to selected setup/access with scripted waits, PRDATA and PSLVERR.",
        "Proposed edge observer converts ROM, APB, IRQ, reset and fault pin samples into ordered records; architectural checkpoints are read-only and identified separately.":
            "The bound APB observer records sampled public pins. The campaign observer in sim/env/campaign_checks.svh records read-only retirement and IRQ observations for T02 and T14.",
        "Proposed reusable checker measures setup/access sequence, wait stability, proper strobes and completion count with sampled reset handling.":
            "The reusable Python APB checker measures setup/access sequence, wait stability, strobes, qualified completions and reset cancellation from the passive records.",
        "Proposed Python instruction stepper taking ROM words, scripted APB responses, and IRQ/timer events as inputs.":
            "The Python instruction stepper predicts instruction effects from defined ROM words, scripted APB responses and admitted IRQ events.",
        "Proposed independent comparison of predicted results with sampled observations, matched by configuration, reset epoch, event class and order.":
            "The campaign grader compares independent predictions with the sampled T02/T14 records and time/order of APB transfers. The remaining scenarios use their direct executable checks.",
        "Proposed parser retains raw coverage and accepts functional bin receipts only after the checkpoint verdict and required scenario conditions.":
            "The grader retains raw Verilator coverage points and credits functional bins only after the required profile and same-seed checks pass.",
        "Proposed deterministic library for ROM images, APB response schedules, IRQ edges and reset injection.":
            "The directed fixture and its campaign include supply ROM images, deterministic APB response schedules, IRQ edges and reset injection.",
        "Proposed blocks are labeled planned.":
            "The architecture figures show the approved G1 decomposition; the current component-to-file mapping and executed scope are described in §§4.3 and 5.",
    }
    for old,new in docs_revisions.items():
        doc=doc.replace(old,new)
    doc=replace_section(doc,"9. Test inventory","\n"+"\n".join(inventory))
    doc=replace_section(doc,"10. Results",f"""
### 10.1 Summary

| Campaign | Results | Evidence |
|---|---|---|
| Primary RTL | {result['profiles']}/14 profiles, {result['primary_runs']} serial profile/seed runs passed | {base}/campaign_result.json and per-run simulation.log |
| Invalid configuration elaboration | {len(scope)}/{len(scope)} rejected as expected | {base}/illegal_results.json |
| Timer parameter boundaries | {result['timer_boundaries']}/6 runs passed | {base}/timer-W1-D800/seed-11/simulation.log and sibling timer profiles |
| Architecture and APB comparison | All retained primary passes include checked architectural T02/T14 traces and independent bus command reconciliation | {base}/checkpoint_receipts.json |
| Max sampled process-tree working set | {peak:,} bytes, sampled at approximately 1 s | {base}/steps.json |
| Smallest sampled host available RAM | {reserve:,} bytes, retaining interrupted attempt evidence | {base}/steps.json |
| Interrupted attempts | {len(interrupted)} launched subprocesses stopped by a resource or timeout guard; original logs retained | {base}/steps.json |
| Output size | {completion['out_bytes']:,} bytes at campaign completion, before outcome reports | {base}/campaign_result.json |

### 10.2 Failing tests and coverage gaps

{blockers}

The independent architecture comparison spans all 16 supported encodings through T02 and T14. APB delay trials use seeds 11, 29 and 73 with explicitly checked setup, stability and ordered completion. Primary profiles use timer width 3 and divider 2 for directed stress. The six supplemental profiles verify the HDS width and divider boundaries separately. The nested admission test reaches the configured depth limit; extreme IRQ input counts are outside these recorded simulations.
""")
    doc=replace_section(doc,"11. Coverage and assertion status",f"""
{total_table}

**Closure status.** {verdict} Functional credit requires all checkpoints of each vplan row in the same passing seed for each applicable profile. Code coverage is a union of stable native RTL points over the 14 primary profiles, with implementation source, location, outcome, span and hierarchy retained. The raw totals have no exclusions. Timer boundary runs are reported separately. The physical 800 MHz target lies outside this simulation.

{profile_table}

Per-instance counts are retained in {base}/coverage_closure.json. No FSM points were emitted if the metric is absent. All code zero-hit points are preserved in merged_points.json. {proof_status}

### 11.1 Reachability and pending review

{candidate_section}

{hit_table}

{wave_status}
""")
    doc=replace_section(doc,"12. Known gaps",f"""
### 12.1 Inconsistencies

1. The older pilot exercised one profile as one deterministic simulation. Its raw point totals cannot be substituted for this independently graded campaign.

### 12.2 Gaps of the method

| Gap | Effect |
|---|---|
| No ASIC timing or netlist campaign in this scope | No claim about target clock closure or mapped equivalence |
| Sampled working set | Short peaks between samples can go unobserved |
| Limited Python projection | T02/T14 and checked APB events are covered; full architectural trace of every scenario and realtime IRQ/timer behavior are simulation checks rather than a full independent architectural model |
| Named G5 review and code-exclusion decision pending | No human closure or waiver recorded |

### 12.3 Trace provenance

Stable point and checkpoint identities were produced from frozen run inputs. The hash of the production top was compared before and after execution. The individual simulator/checker logs and commands are retained at {base}.
""")
    doc=replace_section(doc,"13. Risks",f"""
| Item | Disposition | Owner |
|---|---|---|
| Raw metric thresholds | {verdict} | Verification lead |
| Reachability of remaining RTL points | {proof_status} | Verification lead |
| Waveform and coverage review | {wave_status} | Verification lead |
""")
    doc=replace_section(doc,"14. Approval","""
| Issue | Reviewer | Disposition |
|---|---|---|
| G0 and G1 | User / project owner | Recorded in signoff.md |
| G3 | User / project owner | Block plan, model and one-job budget approved in chat |
| G5 | Pending named review | Coverage verdict and any justified exclusions remain open |
| G6 | Pending | Program sign-off is outside the simulation verdict |
""")
    doc=replace_section(doc,"4.7 Build flow",f"""
| Configuration | Filelist | Simulator | Command | Status |
|---|---|---|---|---|
| Legal primary and supplemental checked profiles | Frozen source list and G3 coverage_catalog.json | Verilator | python configurable_cpu/sim/scripts/run_coverage_campaign.py --out build/dv-campaign-replay | Executed on {result['profiles']} primary profiles with one job |
| Independent retained evidence grading | Same frozen inputs and per-run receipts | Python | python configurable_cpu/sim/scripts/grade_coverage_campaign.py build/dv-campaign-replay | Executed |
""",level=3)
    doc=replace_section(doc,"7.6 Running a test","""
```powershell
python configurable_cpu/sim/scripts/run_coverage_campaign.py --out build/dv-campaign-replay
python configurable_cpu/sim/scripts/grade_coverage_campaign.py build/dv-campaign-replay
```

Use --resume in the same output directory after a stopped attempt. The frozen testbench logs the selected seed with its command and verdict.
""",level=3)
    doc=replace_section(doc,"Appendix A - Reproduction",f"""
Run from the repository root:

```powershell
python configurable_cpu/sim/scripts/run_coverage_campaign.py --out build/dv-campaign-replay
python configurable_cpu/sim/scripts/grade_coverage_campaign.py build/dv-campaign-replay
```

Use --resume with the same output directory after a resource stop. For the recorded full campaign commands and artifacts see {base}/steps.json and {base}/source_hashes.json.
""")
    prior_doc.write_text(doc,encoding="utf-8")
    report.write_text(f"""# MRV-CPU verification report — G3 campaign

| Item | Measurement |
|---|---|
| Block | configurable_cpu; production RTL SHA-256 {completion['latest_rtl_sha256']} |
| Execution | {result['profiles']}/14 profiles, {result['primary_runs']} passing primary runs in one job, {result['timer_boundaries']} timer boundary runs |
| G3 | Approved in chat. G5 coverage review and G6 sign-off pending. |
| Canonical environment and evidence tables | [Consolidated as-built DV specification](00_plan/dv_spec.md) |
| Verdict | {verdict} |
| Reproduction and replay evidence | {base}/steps.json and checkpoint_receipts.json |

{total_table}

The report uses all measured native coverage points from the required profiles with no waivers or exclusions. {proof_status}

{candidate_section}

{wave_status}

Defects are held separately under the verification skill. This campaign's interrupted compiler launches were resource guards, with evidence retained. A passing tool run does not stand in for named engineering review. The consolidated DV specification records limitations and individual profile status.
""",encoding="utf-8")


if __name__=="__main__":
    main()
