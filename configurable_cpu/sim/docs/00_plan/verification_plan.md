# MRV-CPU block verification plan

| Field | Value |
|---|---|
| Issue | G0 approved in chat, 2026-12-14 |
| Scope | `configurable_cpu`, top `m_vlsit_mrv_cpu`, CPU RTL frozen for this campaign |
| Authority | HDS v0.9 §§4–12, 15 and 19, SHA-256 `1279d62f77569d520bb14c70f93ab8f6124932c139d797c0543e5ee39e5824c3` |
| Protocol | HDS REF-001, Arm IHI 0024 Issue D §§2.1, 3.1–3.5, 4.1 and Appendix C |
| Review | [Gate record](signoff.md); G1 environment review pending |

## Scope and risk

Exercise all 14 legal profiles `S1/M2/M3/M4 × direct/BIU × applicable combinational/macro ROM`. Macro ROM requires M2–M4. Check rejected configurations separately. Include timer and interrupt parameter boundaries as HDS §15 requires. The approved resource, performance and physical timing requirements REQ-PERF-001/002/003 remain tracked in HDS §19 outside this simulation closure denominator. Foundry ROM timing, SoC power behavior, analog clock-domain effects and implementation sign-off require separate evidence. The two legacy CPU trees are outside this campaign.

[requirements.txt](requirements.txt) is the proposed verification requirement inventory. [vplan.csv](vplan.csv) links each requirement to scenarios, checker IDs, planned bins, profiles and failure modes. [checkpoints.csv](checkpoints.csv) gives five distinct proposed checks for each planned test family. Prior regression evidence is a bring-up reference. Coverage percentages, formal results and named approvals remain pending.

### Function to test matrix


| Function | Combined tests | Single-function tests | Status |
|---|---|---|---|
| REQ-PARAM-001 | configuration | - | combined covered |
| REQ-ROM-001 | control_flow; isa_faults; configuration | - | combined covered |
| REQ-ISA-001 | control_flow; timer_wfi; isa_faults; reference_equivalence | - | combined covered |
| REQ-FUNC-001 | control_flow; legal_bus_fuzz; reference_equivalence | - | combined covered |
| REQ-APB-001 | control_flow; timer_wfi; isa_faults; legal_bus_fuzz | - | combined covered |
| REQ-INT-001 | control_flow; reset_collision; macro_irq; nested_irq | - | combined covered |
| REQ-RESET-001 | reset_collision | - | combined covered |
| REQ-ROM-002 | reset_collision; macro_irq | - | combined covered |
| REQ-APB-002 | reset_collision; legal_bus_fuzz | - | combined covered |
| REQ-FAULT-001 | reset_collision; error_halt | - | combined covered |
| REQ-APB-003 | error_halt | - | combined covered |
| REQ-FETCH-001 | macro_irq; reference_equivalence | - | combined covered |
| REQ-VER-001 | macro_irq; reference_equivalence | - | combined covered |
| REQ-INT-002 | nested_irq | - | combined covered |
| REQ-TMR-001 | timer_wfi | - | combined covered |

## Environment options for review

This section records the architecture options for the G0 plan. The consolidated [G1 design verification specification](dv_spec.md) contains editable draw.io diagrams, interfaces, build and replay flow, testbench, checkers, model, coverage and planned regression. Its supersession table identifies the earlier [verification notes](../../dv_spec.md). The campaign verdict and evidence index belong in `sim/docs/verification_report.md` under R-259.

Option A, recommended, extends the existing SystemVerilog ROM and APB Bus Functional Models (BFMs) with an independent Python architectural predictor and scoreboarding. Example: a Python program emits a checked architectural/APB trace for the same ROM image executed by each profile. Use the current Verilator toolchain and no release-qualified Verification IP (VIP).

Option B builds a separate C++ Verilator harness around the CPU ports and an independent reference model. Example: the C++ harness drives each APB ACCESS cycle and compares its stream to separately generated reference transactions. This gives precise cycle observability and needs a new driver and test migration. A user-specified environment remains possible. Neither option is approved yet.

## Coverage contract proposed for G0

| Metric | Target and denominator |
|---|---|
| Functional | ≥95% of frozen applicable functional bins after qualification. A bin earns credit only when its stimulus and required checks execute and pass in the same run. Required fault/reset/IRQ boundary bins must all pass. |
| Code line and branch | ≥95% for **each** metric, merged across the 14 profiles, with per-profile and per-instance counts. Include production CPU/CSR/tie sources in the frozen scope and omit stimulus/fixture code. |
| Conditions, toggle, FSM and other supported metrics | Publish available raw and merged counts, with distinct denominators. Targets beyond line/branch and functional are proposed for reporting only. Unavailable metrics are identified explicitly. |
| Assertions and mutations | Count executions, failures and vacuity per property. Qualify critical checkers with known-good results and representative rejected faults. Keep raw results and the list of undetected mutants. |

Use minimum one hit for applicable functional and code coverage points. Freeze the metric keys and merge rules before stimulus. Preserve raw denominators and zero-hit points, report unreachable candidates individually, and credit exclusions only after named approval. Parameter-specific obligations are reported by configuration. Do not average percentages or treat PASS markers as coverage.

## Test and method allocation

| Priority order pending matrix | Test | Failure mode | Planned method |
|---|---|---|---|
| High | `control_flow` | Boot sequence crosses ROM, arithmetic, aligned control and APB4 with IRQ admission after retirement. | simulation |
| High | `reset_collision` | Reset crosses ROM response, external completion and pending IRQ; no younger side effects survive reset. | formal+simulation |
| High | `error_halt` | PSLVERR during a stalled load competes with IRQ, fault and reset. | formal+simulation |
| High | `macro_irq` | A live macro response and eligible IRQ contend for the next instruction slot. | formal+simulation |
| High | `nested_irq` | Nested vectors share trap context and software admission window. | formal+simulation |
| High | `timer_wfi` | Timer drives local MMIO, wake and optional interrupt without external APB traffic. | formal+simulation |
| High | `isa_faults` | Instruction legality, branch outcomes, load/store and machine CSRs share architectural state. | simulation |
| High | `legal_bus_fuzz` | Legal APB wait-length sweep and consecutive reads/writes stress completion order and register values. | simulation |
| High | `configuration` | Configuration and bring-up states expose incorrect elaboration or integration mapping. | simulation |
| High | `reference_equivalence` | The same ROM workload crosses data, fetch paths, machine state and timing under distinct schedules. | simulation |

## Test to function matrix

Order: combined tests first, the test with the most functions first (R-246).

| Order | Test | Kind | Test type | Priority | Functions exercised | Count | Interaction checked | Requirements |
|---:|---|---|---|---|---|---:|---|---|
| 1 | control_flow | combined | combined | high | REQ-ROM-001; REQ-ISA-001; REQ-FUNC-001; REQ-APB-001; REQ-INT-001 | 5 | Boot sequence crosses ROM, arithmetic, aligned control and APB4 with IRQ admission after retirement. | REQ-ROM-001; REQ-ISA-001; REQ-FUNC-001; REQ-APB-001; REQ-INT-001 |
| 2 | reset_collision | combined | combined | high | REQ-RESET-001; REQ-ROM-002; REQ-APB-002; REQ-FAULT-001; REQ-INT-001 | 5 | Reset crosses ROM response, external completion and pending IRQ; no younger side effects survive reset. | REQ-RESET-001; REQ-ROM-002; REQ-APB-002; REQ-FAULT-001; REQ-INT-001 |
| 3 | macro_irq | combined | combined | high | REQ-FETCH-001; REQ-ROM-002; REQ-INT-001; REQ-VER-001 | 4 | A live macro response and eligible IRQ contend for the next instruction slot. | REQ-FETCH-001; REQ-ROM-002; REQ-INT-001; REQ-VER-001 |
| 4 | reference_equivalence | combined | combined | high | REQ-ISA-001; REQ-FUNC-001; REQ-VER-001; REQ-FETCH-001 | 4 | The same ROM workload crosses data, fetch paths, machine state and timing under distinct schedules. | REQ-ISA-001; REQ-FUNC-001; REQ-VER-001; REQ-FETCH-001 |
| 5 | isa_faults | combined | fault_injection | high | REQ-ISA-001; REQ-APB-001; REQ-ROM-001 | 3 | Instruction legality, branch outcomes, load/store and machine CSRs share architectural state. | REQ-ISA-001; REQ-APB-001; REQ-ROM-001 |
| 6 | legal_bus_fuzz | combined | constrained_random | high | REQ-APB-001; REQ-APB-002; REQ-FUNC-001 | 3 | Legal APB wait-length sweep and consecutive reads/writes stress completion order and register values. | REQ-APB-001; REQ-APB-002; REQ-FUNC-001 |
| 7 | timer_wfi | combined | combined | high | REQ-TMR-001; REQ-ISA-001; REQ-APB-001 | 3 | Timer drives local MMIO, wake and optional interrupt without external APB traffic. | REQ-TMR-001; REQ-ISA-001; REQ-APB-001 |
| 8 | configuration | combined | directed | high | REQ-PARAM-001; REQ-ROM-001 | 2 | Configuration and bring-up states expose incorrect elaboration or integration mapping. | REQ-PARAM-001; REQ-ROM-001 |
| 9 | error_halt | combined | fault_injection | high | REQ-APB-003; REQ-FAULT-001 | 2 | PSLVERR during a stalled load competes with IRQ, fault and reset. | REQ-APB-003; REQ-FAULT-001 |
| 10 | nested_irq | combined | combined | high | REQ-INT-002; REQ-INT-001 | 2 | Nested vectors share trap context and software admission window. | REQ-INT-002; REQ-INT-001 |

Run deterministic smoke first for tool and checker bring-up. Execute the coverage campaign in the order of the generated function/test matrix, preserving targeted fault tests and reproducing gaps with fixed seeds. For bounded safety properties, try formal first on APB completion, reset priority, macro cancellation and IRQ admission. Eventual-completion properties declare fairness. Safety checks permit arbitrary APB wait. If the existing formal stack cannot elaborate a property, record it as not run and retain the simulation result separately.

## Evidence, resource limits and approval

Require a qualified comparison engine and active checkers, raw coverage, command, config, seed and first failing log line per run, distinct waveforms for the ten test families above, source hashes, reviewed exclusions and cold replay. Store evidence beside the verification sources, preserving the existing bench and its documentation via the compatibility map in the G1 design specification. Start serial under the [proposed RAM, disk and waveform budget](../../env/resource_budget.json). Review that budget and measure a bounded pilot before the campaign. Tool preflight found Verilator 5.053, Python 3.12 and the bundled Yosys/SymbiYosys executables. This is a tool inventory, with coverage producer and proof execution still pending. All rule and gate records identify measured results and pending reviews separately.
