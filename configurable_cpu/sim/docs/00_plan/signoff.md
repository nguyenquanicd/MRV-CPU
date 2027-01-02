# Verification gate record

| Gate | Status | Approver | Date | Evidence |
|---|---|---|---|---|
| G0 | Approved in chat | User (project owner; personal name not supplied) | 2026-12-14 | “Duyệt DV plan”; verification_plan.md and vplan.csv |
| G1 | Approved in chat | User (project owner; personal name not supplied) | 2026-12-14 | “Duey6t5”, interpreted as “Duyệt” for recommended Option A and serial pilot budget |
| G3 | Approved in chat | User (project owner; name not supplied) | 2026-12-14 | Block verification plan, model, coverage contract and 1-job campaign budget approved. |
| G5 | Pending approval for `8cf2a6b` | | | [Coverage decision](#g5-coverage-decision) |
| G6 | Pending approval for `8cf2a6b` | | | [Final sign-off](#g6-final-sign-off) |

The ready-for-review baseline is `8cf2a6ba9c466ad8a923ea286cd885851d5cafac`. The [verification report](../verification_report.md) links the frozen evidence bundle and states the current results.

## G5 coverage decision

**Requested decision.** Accept the raw coverage baseline with zero exclusions. Functional coverage is 33/33 (100.00%), line coverage is 155/159 (97.48%), and branch coverage is 163/170 (95.88%). All mandatory functional bins passed. The report gives a disposition for each uncovered line or branch point and lists the reporting-only metrics.

| Record field | Entry |
|---|---|
| Decision | Pending |
| Reviewer name | |
| Decision date | |
| Comments or required follow-up | |

The 2026-12-14 approval, “Duyệt 4 điểm nhưng ghi rõ trong báo cáo”, covered four line points on a different RTL snapshot. That approval expired when the frozen RTL changed. The original [approval record](../../coverage/approved_line_exclusions.json) remains the historical record.

## G6 final sign-off

**Requested decision.** Approve block verification after the G5 decision and named waveform review are recorded. Review the clean campaign, defect disposition, and residual risks below. The campaign completed 42 primary simulations, six timer boundary simulations and six expected elaboration rejections. Reachability induction passed on all 14 profiles. Separate checks passed for M2 boot and both out-of-ROM trap-vector cases.

| Item | Evidence or disposition |
|---|---|
| Named waveform review | Pending. Ten priority windows and five supplemental slices are in the [evidence bundle](../evidence/8cf2a6b/g6-evidence.zip). Record the reviewer, date and disposition below. |
| Defect disposition | No unexpected functional failures or mandatory checkpoint misses were observed in this campaign. Review the current defect register and record the disposition of any open items before approval. |
| Scope and residual risks | The campaign uses two-state functional models and clock-edge waveform samples. Independent architectural comparison covers T02 and T14. Extreme IRQ counts are outside the measured profiles. Characterized ROM and ASIC timing belong to implementation sign-off. |
| Resource evidence | The replay used one job with disk guards. WSL does not provide Windows process-tree RAM samples to the runner. |

| Record field | Entry |
|---|---|
| Waveform reviewer name | |
| Waveform review date and disposition | |
| G6 decision | Pending |
| G6 approver name | |
| G6 decision date | |
| Defect disposition and accepted residual risks | |
