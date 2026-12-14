# MRV-CPU verification report — G3 campaign

| Item | Measurement |
|---|---|
| Block | configurable_cpu; production RTL SHA-256 64e2102c9b84c5407ede789a6df19defdfa58a191c309d211fda8b0f0a366ba6 |
| Execution | 14/14 profiles, 42 passing primary runs in one job, 6 timer boundary runs |
| Gates | G3 approved. G5 approval recorded for the four line exclusions. G6 sign-off pending. |
| Canonical environment and evidence tables | [Consolidated as-built DV specification](00_plan/dv_spec.md) |
| Verdict | The three campaign targets pass with the four approved line exclusions applied. Raw line coverage remains 94.37%. |
| Reproduction and replay evidence | build/dv-g3-campaign-v1/steps.json and checkpoint_receipts.json |

| Metric | Hit / total | Coverage | Status |
|---|---:|---:|---|
| Functional | 33/33 | 100.00% | PASS |
| Line, raw | 67/71 | 94.37% | Below 95% (retained for audit) |
| Line, after four G5 exclusions | 67/67 | 100.00% | PASS |
| Branch | 133/136 | 97.79% | PASS |
| expr | 4393/4821 | 91.12% | Reporting only |
| toggle | 13773/18536 | 74.30% | Reporting only |

The report preserves all measured native points in the raw results and shows the G5-adjusted line result separately. Reachability induction passed in 14/14 profiles. See build/dv-g3-coverage-proofs/proof_summary.json. G5 approved exactly four line-point exclusions. Raw coverage data remains available unchanged.

| Approved line point | Requirement | Why unreachable after reset | Evidence | Alternative coverage |
|---|---|---|---|---|
| rtl/csr/m_vlsit_csr_mrv_cpu.sv:385 | REQ-APB-001, REQ-TMR-001 | The captured CSR address is in 0x0/0x4/0x8/0xc, which the read mux enumerates. | p_csr_address | T08 and timer boundary runs cover mapped local transactions. |
| rtl/m_vlsit_mrv_cpu.sv:917 | REQ-ISA-001, REQ-APB-001 | Every saved bus address is word-aligned. The local guard enumerates all four aligned low nibbles. | p_word_request and p_apb_address | Misaligned-word trap and local-MMIO access checks. |
| rtl/m_vlsit_mrv_cpu.sv:948 | REQ-APB-001/002/003, REQ-RESET-001 | The APB FSM resets to IDLE and does not enter its unused encoding. | p_apb_state | APB checker covers setup, waits, completion and cancellation at reset. |
| rtl/m_vlsit_mrv_cpu.sv:682 | REQ-FUNC-001, REQ-VER-001, REQ-RESET-001 | The 2-bit core state enum explicitly covers all four encodings in the case table. | Static exhaustive state-domain argument, RTL lines 168–173 and 669–682 | Retirement latency and reset checks on all four schedules. |

The project owner approved these four line points on 2026-12-14. The block verification lead owns the exclusion record. Approval expires if the frozen RTL, profile set, point identity or reset/coverage assumptions change. See the [G5 exclusion record](../coverage/approved_line_exclusions.json). No other metric or point was excluded.

Captured 10 sampled priority windows. See build/dv-g3-priority-waves/wave_index.json. Named waveform review remains pending.

Defects are held separately under the verification skill. This campaign's interrupted compiler launches were resource guards, with evidence retained. A passing tool run does not stand in for named engineering review. The consolidated DV specification records limitations and individual profile status.
