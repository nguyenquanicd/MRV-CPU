# Verification gate record

| Gate | Status | Approver | Date | Evidence |
|---|---|---|---|---|
| G0 | Approved in chat | User (project owner; personal name not supplied) | 2026-12-14 | “Duyệt DV plan”; verification_plan.md and vplan.csv |
| G1 | Approved in chat | User (project owner; personal name not supplied) | 2026-12-14 | “Duey6t5”, interpreted as “Duyệt” for recommended Option A and serial pilot budget |
| G3 | Approved in chat | User (project owner; name not supplied) | 2026-12-14 | Block verification plan, model, coverage contract and 1-job campaign budget approved. |
| G5 | Approved for `8cf2a6b` | Project owner (approval in chat) | 2027-01-02 | [Coverage decision](#g5-coverage-decision) |
| Priority waveform review | Approved for `8cf2a6b` | Project owner (approval in chat) | 2027-01-02 | [Waveform and checker review](#priority-waveform-and-checker-review) |
| G6 | Approved for `8cf2a6b` | Project owner (approval in chat) | 2027-01-02 | [Final sign-off](#g6-final-sign-off) |

The approved RTL baseline is `8cf2a6ba9c466ad8a923ea286cd885851d5cafac`. The [verification report](../verification_report.md) links the results and the frozen evidence bundle.

The project owner recorded this approval in chat on 2027-01-02.

> I approve the G5 coverage results, priority waveform review, must include the checkers, and G6 sign-off for 8cf2a6b.

## G5 coverage decision

The project owner accepted the raw coverage baseline with zero exclusions. Functional coverage is 33/33 (100.00%), line coverage is 155/159 (97.48%), and branch coverage is 163/170 (95.88%). All mandatory functional bins passed. The [verification report](../verification_report.md#uncovered-line-and-branch-points) gives the disposition of each uncovered line and branch point.

The 2026-12-14 approval, “Duyệt 4 điểm nhưng ghi rõ trong báo cáo”, covered four line points on a different RTL snapshot. The [historical approval record](../../coverage/approved_line_exclusions.json) retains that decision.

## Priority waveform and checker review

The project owner approved the ten priority windows and five supplemental slices. The [evidence bundle](../evidence/8cf2a6b/g6-evidence.zip) includes the frozen checker sources, APB receipts for all 48 simulations, independent oracle and checkpoint receipts, reachability results, and the priority replay's checker result. The [checker inventory](../verification_report.md#checkers) identifies the scope and counts. The bundle's `checkers/manifest.json` binds the checker sources and results to the approved RTL revision.

## G6 final sign-off

The project owner approved block verification for the stated baseline and scope. The campaign completed 42 primary simulations, six timer boundary simulations and six expected elaboration rejections. Reachability induction passed on all 14 profiles. The M2 boot and both out-of-ROM trap-vector cases passed in separate regression runs.

| Item | Recorded disposition |
|---|---|
| Campaign defects | The approved campaign recorded zero unexpected functional failures, mandatory checkpoint misses or APB checker errors. |
| Residual risks and scope | Two-state functional models and rising-edge waveform samples. Independent architectural comparison covers T02 and T14. Extreme IRQ counts are outside the measured profiles. Characterized ROM and ASIC timing belong to implementation sign-off. |
| Resource evidence | One serial job with disk guards. The runner reports Windows process-tree RAM samples when run on Windows. |
