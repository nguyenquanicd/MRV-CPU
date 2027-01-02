# MRV-CPU configurable core — Design Verification Specification

| Item | Value |
|---|---|
| Document | dv_spec.md |
| IP | configurable_cpu / m_vlsit_mrv_cpu |
| Version | 0.4 |
| Issue | as-built (G3 coverage campaign) |
| Date | 2026-12-14 |
| Status | Draft for engineering review. No part of this document is a sign-off. |
| Author | OpenAI Codex |
| Companion documents | [vplan.csv](vplan.csv), [checkpoints.csv](checkpoints.csv), [requirements.txt](requirements.txt), [signoff.md](signoff.md), [G3 coverage catalog](../../env/coverage_catalog.json). Pilot run records are under build/dv-coverage-pilot-s2-monitored. No RTL source was changed for the campaign. |
| Diagram source | figures/environment.drawio, figures/testbench.drawio, figures/predictor.drawio, figures/option_b.drawio |

**How to read this document.** Sections 1–4 define scope, interfaces and choices. Sections 5–8 define the proposed environment and how it judges a test. Sections 9–14 give the inventory, evidence status and approvals. References identified as repository paths and lines were read on 2026-12-14. Planned components and commands are explicitly distinguished from existing assets. The existing RTL and HDS bench are unchanged. New verification-only tools and qualification checkers are listed in §4.3.

The results and approval history in §§9–14 describe the 2026-12-14 baseline. For the current `8cf2a6b` results and pending G5 and G6 decisions, see the [verification report](../verification_report.md) and [gate record](signoff.md).

## 1. Introduction

### 1.1 Purpose
Verify the configurable CPU that runs ROM firmware for power, clock and reset control. This block-level campaign assesses the CPU contract rather than full-chip behavior.

### 1.2 Scope
In scope are 14 legal fetch/schedule profiles, invalid elaborations, the 16 supported instruction encodings, reset, APB4, nested IRQ and the local timer. Cover timer width/divider and IRQ depth boundaries specified in `docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md:393-403`. Out of scope are legacy CPU variants, physical timing and ROM characteristics, SoC power-state sequences, and analogue metastability. HDS requirements REQ-PERF-001/002/003 remain open in the physical implementation flow.

### 1.3 References

| Key | Document |
|---|---|
| HDS | `docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md:74-102`, interface at lines 332–354, verification at lines 2303–2335 and decisions at lines 2390–2407 |
| APB4 | Arm IHI 0024 Issue D §§2.1, 3.1–3.5, 4.1 and Appendix C, incorporated as HDS REF-001 |
| DV | [G0 plan](verification_plan.md) and [gate record](signoff.md) |
| Prior bench | `configurable_cpu/sim/dv_spec.md:3-24` |

### 1.4 Abbreviations

| Term | Meaning |
|---|---|
| DUT / RTL | Device under test / register-transfer level |
| BFM / APB4 | Bus functional model / AMBA Advanced Peripheral Bus, Issue C signaling |
| IRQ / CSR | Interrupt request / control and status register |
| ISA / ROM | Instruction set architecture / read-only memory |

### 1.5 DUT boundary

| Item | Value | Source |
|---|---|---|
| Top | m_vlsit_mrv_cpu | HDS §6.2 |
| Inside | Fetch selection, core, CSR, APB4 requester, timer and IRQ admission | HDS §5–6 |
| Outside | ROM storage model, APB4 endpoint, asynchronous pins and reset stimulus | HDS §6.2 and §15 |
| Configuration | 14 legal profile combinations, plus selected invalid elaborations and IRQ/timer boundaries | HDS §4, §8 and §15 |

### 1.6 Superseded documents

| Earlier document | Contents | Replaced by |
|---|---|---|
| [Legacy bench notes](../../dv_spec.md) | Environment summary, cases and replay | §§4–11, with legacy files retained in place |
| [G0 verification plan](verification_plan.md) | Campaign scope, targets and options | Detailed environment in §§1–8; G0 plan retained as approval evidence |

## 2. Verification strategy

### 2.1 Goals

1. Check architectural state transitions and the exact ISA subset against an independent instruction predictor.
2. Check ROM valid-slot association, reset and interrupt collisions against an edge-based observation model.
3. Check APB4 command order, backpressure, fault halt and reset recovery with an independent pin checker.
4. Check IRQ priority, depth, return and timer tick boundaries with a firmware-visible predictor and targeted properties.
5. Measure functional coverage and code line and branch coverage separately against approved targets.

### 2.2 Levels

| Level | Scope | Location | Tool | Oracle |
|---|---|---|---|---|
| Block | End-to-end CPU | sim | Verilator, Python; candidate SymbiYosys flow | ISA predictor, port scoreboards and assertion checkers |
| Component | Local verification components only | Proposed env/ and models/ | Python and Verilator | Known-answer inputs and fault injections |

### 2.3 Principles
Use HDS and incorporated protocol clauses to derive expectations. Preserve the original DUT. Keep monitors passive, inputs deterministic and checking active. Expose an unvisited checkpoint as a gap. Retain the ordered evidence from which each verdict and coverage count is produced.

### 2.4 Method allocation

| Feature | Unit | Block | Reference model | Monitor/assertion | Status |
|---|---|---|---|---|---|
| ISA, latency and profiles | Known-answer predictor | Firmware matrix | Instruction model | Retirement/PC comparison | Planned |
| ROM and reset | Validity rules | Macro/direct and interrupt collision | Request-slot predictor | Association and reset priority | Planned |
| APB4, halt and recovery | Endpoint faults | Traffic and error injection | Expected command/response stream | Setup, wait and completion | Planned |
| IRQ, WFI and timer | Priority/tick calculations | IRQ vectors, nested flows and timer boundary | Logical event model | Side effects and timing | Planned |

### 2.5 Goals that drive the environment

| Goal | Value | Source |
|---|---|---|
| Tool reuse | Existing SystemVerilog bench and Verilator, Python for proposed reference vectors | `scripts/regression.py:143` |
| Vertical/horizontal reuse | Reuse passive APB4 checker in later integration; keep instruction semantics specific to MRV | G0 plan |
| Campaign | 10 test families with 50 proposed checkpoints, across applicable profiles | `configurable_cpu/sim/docs/00_plan/checkpoints.csv:1` |
| Schedule and owner | Review before implementation; execution budget proposed below | G0 plan and resource budget |

### 2.6 Traceability

```text
python $SKILL/scripts/vlsit_verify_plan.py matrix configurable_cpu/sim/docs/00_plan/vplan.csv
```

The table summarizes the approved plan. The campaign graded the 33 obligations. Source-bound run inputs and per-seed checkpoint evidence are available in build/dv-g3-campaign-v1/checkpoint_receipts.json.

| Requirement | Testcases | Checks | Coverage bins | Latest result |
|---|---|---|---|---|
| REQ-APB-001 | control_flow, timer_wfi, isa_faults, legal_bus_fuzz | chk_control_flow_ordered_io, chk_timer_wfi_local_isolation, chk_isa_faults_misaligned_mmio, chk_legal_bus_fuzz_setup_before_access | bin_control_flow_req_apb_001, bin_timer_wfi_req_apb_001, bin_isa_faults_req_apb_001, bin_legal_bus_fuzz_req_apb_001 | Planned / not run |
| REQ-APB-002 | reset_collision, legal_bus_fuzz | chk_reset_collision_no_apb_retire, chk_legal_bus_fuzz_stable_wait, chk_legal_bus_fuzz_no_early_commit, chk_legal_bus_fuzz_response_order | bin_reset_collision_req_apb_002, bin_legal_bus_fuzz_req_apb_002 | Planned / not run |
| REQ-APB-003 | error_halt | chk_error_halt_wait_ignore_error, chk_error_halt_matched_error | bin_error_halt_req_apb_003 | Planned / not run |
| REQ-FAULT-001 | reset_collision, error_halt | chk_reset_collision_clear_fault, chk_error_halt_faulting_pc, chk_error_halt_no_writeback, chk_error_halt_no_irq_until_reset | bin_reset_collision_req_fault_001, bin_error_halt_req_fault_001 | Planned / not run |
| REQ-FETCH-001 | macro_irq, reference_equivalence | chk_macro_irq_fetch_route, chk_reference_equivalence_route_stream | bin_macro_irq_req_fetch_001, bin_reference_equivalence_req_fetch_001 | Planned / not run |
| REQ-FUNC-001 | control_flow, legal_bus_fuzz, reference_equivalence | chk_control_flow_cycle_count, chk_legal_bus_fuzz_returned_data, chk_reference_equivalence_arch_stream | bin_control_flow_req_func_001, bin_legal_bus_fuzz_req_func_001, bin_reference_equivalence_req_func_001 | Planned / not run |
| REQ-INT-001 | control_flow, reset_collision, macro_irq, nested_irq | chk_control_flow_irq_after_io, chk_reset_collision_no_irq_entry, chk_macro_irq_saved_pc, chk_macro_irq_entry_vector, chk_nested_irq_pending_retention | bin_control_flow_req_int_001, bin_reset_collision_req_int_001, bin_macro_irq_req_int_001, bin_nested_irq_req_int_001 | Planned / not run |
| REQ-INT-002 | nested_irq | chk_nested_irq_source_priority, chk_nested_irq_depth_limit, chk_nested_irq_return_context, chk_nested_irq_deferred_irq | bin_nested_irq_req_int_002 | Planned / not run |
| REQ-ISA-001 | control_flow, timer_wfi, isa_faults, reference_equivalence | chk_control_flow_alu_signature, chk_timer_wfi_wfi_resume, chk_isa_faults_bad_opcode_trap, chk_isa_faults_bad_rd_trap, chk_isa_faults_jalr_no_link, chk_reference_equivalence_all_opcodes, chk_reference_equivalence_csr_old_value | bin_control_flow_req_isa_001, bin_timer_wfi_req_isa_001, bin_isa_faults_req_isa_001, bin_reference_equivalence_req_isa_001 | Planned / not run |
| REQ-PARAM-001 | configuration | chk_configuration_accepted_profile, chk_configuration_reject_single_macro, chk_configuration_reject_bad_cycles, chk_configuration_reject_bad_timer | bin_configuration_req_param_001 | Planned / not run |
| REQ-RESET-001 | reset_collision | chk_reset_collision_restart_pc | bin_reset_collision_req_reset_001 | Planned / not run |
| REQ-ROM-001 | control_flow, isa_faults, configuration | chk_control_flow_boot_pc, chk_isa_faults_bounds_mepc, chk_configuration_boundary_map | bin_control_flow_req_rom_001, bin_isa_faults_req_rom_001, bin_configuration_req_rom_001 | Planned / not run |
| REQ-ROM-002 | reset_collision, macro_irq | chk_reset_collision_cancel_word, chk_macro_irq_old_word_discard | bin_reset_collision_req_rom_002, bin_macro_irq_req_rom_002 | Planned / not run |
| REQ-TMR-001 | timer_wfi | chk_timer_wfi_exact_expiry, chk_timer_wfi_write_cancel, chk_timer_wfi_max_program | bin_timer_wfi_req_tmr_001 | Planned / not run |
| REQ-VER-001 | macro_irq, reference_equivalence | chk_macro_irq_handler_result, chk_reference_equivalence_profile_cycles | bin_macro_irq_req_ver_001, bin_reference_equivalence_req_ver_001 | Planned / not run |

## 3. Environment options and the user's choice

### 3.1 Option summaries

#### Option A — SystemVerilog with independent Python model
Reuse the ROM driver and regression entry point. Produce expected event streams independently from ROM programs and injection scripts. Implement passive APB4 and ROM observations and bindable checkers in the verification source set. The proposed architecture is shown in §4.1.

#### Option B — Native C++ harness around Verilator
Drive the generated DUT ports with C++ while keeping a separate Python predictor for model independence. The test layer would call a C++ fixture and supply the same ROM and APB interaction vectors. No such harness exists at this issue.

![Option B native Verilator harness](figures/option_b.svg)

[Editable draw.io source](figures/option_b.drawio). Colors follow the legend in §4.1.

### 3.2 Comparison

| Criterion | Option A | Option B |
|---|---|---|
| Test reuse | Existing bench plus reusable scenarios | New common fixture |
| Vertical reuse | Passive SystemVerilog checks can bind in SoC | Host fixture coupled to simulator API |
| Horizontal reuse | ROM/APB models reusable via ports | C++ fixture reusable after adapting port mapping |
| New test effort | Compose scenarios and vectors | Compose C++ driver calls and reference vectors |
| Build effort | Extend existing bench | Build timing and fixture from scratch |
| Simulation speed | Batch vectors, cost pending pilot | Direct port calls, cost pending pilot |
| Stimulus and coverage | Deterministic Python vectors, Verilator coverage and SV checkpoints | Deterministic C++ vectors or files, Verilator coverage |
| Model integration | File-backed expected trace | File-backed expected trace |
| Debug | Reuse existing waveform path | Implement waveform setup in fixture |
| Tools/licenses | Existing Verilator and Python; no commercial VIP required | Existing Verilator and C++ toolchain |
| Learning curve | Existing language and flow | New host scheduling adapter |
| Main risk | Old checks need explicit activity counters | Recreate sampling and reset behavior |
| Fit | Recommended for extending the current bench | Viable if pin-cycle host integration is preferred |

### 3.3 Recommendation
Use Option A. It separates the oracle from the DUT while preserving the existing ROM model and regression tooling.

### 3.4 User choice

| Decision | Value |
|---|---|
| Chosen option | Option A, SystemVerilog plus independent Python model. |
| User's reason or own idea | G1 response verbatim is “Duey6t5”. Interpreted as approval of the recommended option and serial pilot budget. No separate reason was provided. |
| Date and person | 2026-12-14, user approved G0 in chat; G1 approval recorded in signoff.md. |

## 4. Environment architecture

### 4.1 Block diagrams

![Environment](figures/environment.svg)

*Figure 1 — Environment.* [Editable draw.io source](figures/environment.drawio)

![Testbench structure](figures/testbench.svg)

*Figure 2 — Testbench structure.* [Editable draw.io source](figures/testbench.drawio)

Legend — green, active stimulus or wrapper; blue, passive model/checker/monitor; amber, DUT boundary. The numbered arrows map to signals or records listed below each figure. The architecture figures show the approved G1 decomposition; the current component-to-file mapping and executed scope are described in §§4.3 and 5.

### 4.2 Layers
The test selects one scenario, configuration and seed. The scenario layer composes input vectors. The environment layer provides stimulus, passive observation, checks and coverage. The DUT wrapper drives the physical boundary and remains the same across tests.

### 4.3 File map

| File | Status | Role |
|---|---|---|
| sim/tb.sv and sim/mrv_rom_model.sv | Existing | Bench and ROM model from `scripts/regression.py:143` |
| sim/env/apb_monitor.sv | Implemented for pilot | Passive APB recorder bound to public CPU ports |
| sim/models/apb_checker.py | Implemented for pilot | Phase, wait, descriptor, strobe and completion checks; reports per-check activity |
| sim/env/apb_bfm.sv and full architectural pin monitor | Planned | Parameterized endpoint and architectural observations |
| sim/models/isa_model.py, scoreboard.py | Implemented and qualified in limited scope | Independent architectural predictions; ordered reconciliation, with APB T01–T03 qualification |
| sim/env/coverage_sink.py and sim/tests/scenario_library.py | Planned | Checked-bin receipts and deterministic stimulus |
| sim/env/pilot_sources.f and sim/scripts/run_coverage_pilot.py | Implemented for pilot | Frozen inputs, exact commands and Verilator coverage |
| sim/scripts/run_coverage_campaign.py and sim/env/campaign_checks.svh | Executed | Serial frozen-source builds, phase checks, stimulus and retirement observation |
| sim/scripts/grade_coverage_campaign.py | Executed | Compare T02/T14 and APB observations; grade each vplan bin and merge native coverage |

### 4.4 Configuration
Use the HDS defaults and all legal schedule, fetch-path and ROM combinations defined at `docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md:93-104`. HDS §8 defines IRQ count 1–8, nesting 1–4 bounded by implemented sources, timer width 1–32, positive divider and optional timer IRQ. Use explicit timer width/divider cases named in HDS §15. Test timing is relative to sampled edges; working waveform times use the bench clock rather than a production frequency target.

### 4.5 Directory layout
Keep the existing files in place. Add reusable environment in sim/env, independent model in sim/models, scenarios in sim/tests, and retained runs in sim/runs. This file is the authoritative environment description.

### 4.6 Interfaces and signals

| Interface | Signals | Direction from DUT | Clock | Reset | Protocol | Driver and observer |
|---|---|---|---|---|---|---|
| Clock/reset | i_clk_core[1], i_rst_n_core[1] | In | Rising CLK-CORE | Synchronous active-low | HDS §6.2 | tb and passive checkers |
| ROM request | o_imem_addr[32], o_imem_req[1] | Out | CLK-CORE | Reset PC; request low | HDS §§6.2/10.4 | DUT to mrv_rom_model and pin_monitor |
| ROM return | i_imem_data[32] | In | CLK-CORE | Unqualified word ignored | HDS ROM profile | mrv_rom_model to DUT and pin_monitor |
| APB4 request | o_apb_paddr[32], o_apb_pwdata[32], o_apb_pwrite[1], o_apb_psel[1], o_apb_penable[1], o_apb_pstrb[4], o_apb_pprot[3] | Out | CLK-CORE | HDS §6.2 reset and static attributes | APB4 | DUT to apb_bfm and apb_checker |
| APB4 response | i_apb_prdata[32], i_apb_pready[1], i_apb_pslverr[1] | In | CLK-CORE | Sample only on qualified access | APB4 | apb_bfm to DUT and apb_checker |
| IRQ/fault | i_int_ext[PARA_IRQ_NUM], o_sts_fault[1] | In / out | IRQ asynchronous; fault CLK-CORE | Inactive IRQ; fault clears on reset | HDS §§6.2/12 | tb, DUT and pin_monitor |
| Oracle records | epoch, sequence, event class, address/result/value and checker IDs | Internal DV records | Sampled edge tag | New epoch on reset | Planned versioned trace | pin_monitor and isa_model to scoreboard; scoreboard to coverage_sink |

### 4.7 Build flow

| Configuration | Filelist | Simulator | Command | Status |
|---|---|---|---|---|
| Legal primary and supplemental checked profiles | Frozen source list and G3 coverage_catalog.json | Verilator | python configurable_cpu/sim/scripts/run_coverage_campaign.py --out build/dv-campaign-replay | Executed on 14 primary profiles with one job |
| Independent retained evidence grading | Same frozen inputs and per-run receipts | Python | python configurable_cpu/sim/scripts/grade_coverage_campaign.py build/dv-campaign-replay | Executed |

## 5. Component description

### 5.1 mrv_rom_model: Instruction supply
**Purpose.** Return the addressed ROM word at the profile-defined interval. Starts from the scenario image and samples only a qualified request. Interface in HDS §6.2.
**Limitations.** No compiler ROM timing, hold or delay model.
**Internal diagram.** Not needed for the one-input request/one-output response fixture. See Environment.

### 5.2 apb_bfm: Endpoint driver
**Purpose.** The endpoint in sim/tb.sv responds to selected setup/access with scripted waits, PRDATA and PSLVERR. Stimulus changes away from the DUT sample edge.
**Limitations.** One APB4 endpoint and aligned word transfers. No released APB VIP qualification.
**Internal diagram.** Not needed for this single request/response component. See Testbench structure.

### 5.3 pin_monitor: Passive observation
**Purpose.** The bound APB observer records sampled public pins. The campaign observer in sim/env/campaign_checks.svh records read-only retirement and IRQ observations for T02 and T14.
**Limitations.** Observes sampled events, not analogue pin transitions. Cannot infer integer correctness from a fetch address alone.
**Internal diagram.** Not needed for this single record producer. See Figure 3 for consumer coupling.

### 5.4 apb_checker: Protocol verdict
**Purpose.** The reusable Python APB checker measures setup/access sequence, wait stability, strobes, qualified completions and reset cancellation from the passive records.
**Limitations.** Checks transfer integrity. The architectural effect is judged separately.
**Internal diagram.** Not needed for independent protocol assertions. See Testbench structure.

### 5.5 isa_model: Independent predictor
**Purpose.** The Python instruction stepper predicts instruction effects from defined ROM words, scripted APB responses and admitted IRQ events. Derive the 16 instruction effects from HDS §9 and IRQ/trap state from §10–12.
**Limitations.** Architectural comparisons cannot establish exact internal pipeline state, interference from silicon timing or asynchronous settling.
**Internal diagram.** Figure 3 shows the model interface and data flow.

### 5.6 scoreboard: Ordered reconciliation
**Purpose.** The campaign grader compares independent predictions with the sampled T02/T14 records and time/order of APB transfers. The remaining scenarios use their direct executable checks.
**Limitations.** A matching criterion cannot cover an unobserved side effect. The planned observation catalog identifies those limits.
**Internal diagram.** Figure 3 shows expected/actual joins and coverage credit.

![Trace and scoreboard data flow](figures/predictor.svg)

*Figure 3 — Predictor and scoreboard flow.* [Editable draw.io source](figures/predictor.drawio)

### 5.7 coverage_sink: Measured credit
**Purpose.** The grader retains raw Verilator coverage points and credits functional bins only after the required profile and same-seed checks pass.
**Limitations.** Observed coverage measures the executed scenario catalog; it does not prove all behaviors.
**Internal diagram.** Not needed for this report consumer. See Figure 3.

### 5.8 scenario_library: Input composition
**Purpose.** The directed fixture and its campaign include supply ROM images, deterministic APB response schedules, IRQ edges and reset injection. Draw stimulus from HDS-derived legal domains or explicitly named negative cases.
**Limitations.** Fixed seeds sample only a subset of legal stimuli.
**Internal diagram.** Not needed for the composition layer. See Environment and Testbench structure.

## 6. Methodology

### 6.1 Methodology
Qualify oracles before campaign stimulus. Exercise representative known answers and reject injected bad branch, address, IRQ and APB traces. Then run profile smoke and risk-ranked directed and seeded cases.

### 6.2 Reuse design
A test selects a configuration, a seed and library calls. Parameter objects feed the fixture, checkers and predictor. The passive checker can be attached independently. Generated scenarios keep source data and hashes. A needed fixture change belongs in the reusable layer and is recorded in the next issue.

### 6.3 Coverage strategy

The [G3 coverage catalog](../../env/coverage_catalog.json) enumerates the 14 primary profiles and the 33 planned functional bins. The 50 checkpoint IDs are linked to the plan rows. No bin in that catalog has received campaign credit.

| Metric | Target | Denominator |
|---|---:|---|
| Functional | ≥95% | Frozen eligible functional bins; every required fault/reset/IRQ boundary must pass |
| Line | ≥95% | Coverable production-source line points |
| Branch | ≥95% | Coverable production-source branch outcomes |
| Expression, toggle, FSM, assertion activity and mutation | Report separately | Each has its own point or mutant catalog; unsupported metrics called out |

- Merge: merge hits across seeds and the legal configuration matrix by stable tool point keys. Publish counts per instance and configuration. Keep configuration-specific obligations separate.
- Exclusions: keep raw totals and a reviewed exclusion list. An unreachable candidate needs evidence and named approval before it changes a denominator. Unvisited required checkpoints remain gaps or failures.
- Fast closure: grade tests by uncovered requirements, retain fault regressions, use directed reachability and promote useful counterexamples to replayable tests.

### 6.4 Regression and branches

| Tier | Tests | Seeds | Time budget |
|---|---|---|---|
| Pilot | One M2 profile, selected short scenario with coverage | 11 | One job under proposed resource budget, timeout to be calibrated |
| Feature | Ten test families per applicable configuration | 11 directed, 11/29/73 seeded | Serial; 60 s per simulation pending pilot, separate compile timeout |
| Closure | Retained feature suite and targeted gaps | Recorded per run | Stop before disk threshold; review runtime budget after pilot |

| Branch | Applies? | Command or reason |
|---|---|---|
| RTL | Yes | Existing and proposed commands in §4.7 |
| Netlist | Deferred | No usable gate simulation and mapped library package has been identified for this campaign |
| Metastability | Deferred | No reviewed delay-injection adapter or physical CDC model in this issue |
| Formal | Proposed | Compile reviewed properties with the installed SymbiYosys stack, keep solver/assumption and proof/cover records |

## 7. How to write a test

### 7.1 File template
The following is a proposed test-layer skeleton.

```python
def run_case(env):
    # Purpose: verify a selected HDS scenario
    # Priority and requirements: record the source requirement IDs
    # Configuration and preconditions: choose one approved profile and seed
    # Flow: describe reset, ROM program, APB response and IRQ inputs
    # Expected outcomes: cite HDS sections before authoring vectors
    # Checks: list five unique checkpoint IDs, triggers, expected results and deadlines
    # Oracle: name the independent model, checker and scoreboard
    # Defect: describe which failure would be detected
    # Replay: print profile, seed, scenario and exact runner command
    # Waveform: record the retained waveform ID and window
    env.run_scenario("control_flow")
```

### 7.2 Build-time configuration
Existing runner accepts profile selection with --only. Proposed runner accepts --profile, --test, --seed, --coverage and a scoped waveform option. Testcases cannot disable the always-on checker set.

### 7.3 Environment API
Proposed run_scenario loads approved vectors and enforces timeout. expect_checkpoint registers a specification-derived observation and deadline. replay reuses the exact recorded configuration, seed and vectors.

### 7.4 Rules for a test

1. Derive all expected values and legal timing from HDS or referenced protocol.
2. Provide unique checkpoint IDs, active checkers and explicit deadlines.
3. Declare faults at external interfaces with bounded durations. Drive no internal DUT force.
4. Register the test in the manifest and keep waveform and seed reproducible.

### 7.5 Worked example
control_flow boots from the configured ROM vector, executes equivalent ISA operations, emits one checked APB write, then takes an IRQ at the next eligible boundary. The scoreboard checks reset PC, independent arithmetic signature, cycle count, ordered command and IRQ vector.

### 7.6 Running a test

```powershell
python configurable_cpu/sim/scripts/run_coverage_campaign.py --out build/dv-campaign-replay
python configurable_cpu/sim/scripts/grade_coverage_campaign.py build/dv-campaign-replay
```

Use --resume in the same output directory after a stopped attempt. The frozen testbench logs the selected seed with its command and verdict.

### 7.7 Review checklist

| # | Question |
|---|---|
| 1 | Are purpose and expected outcomes traceable? |
| 2 | Are five distinct checks reachable and active? |
| 3 | Are faults bounded and declared? |
| 4 | Does replay preserve seed, vectors and profile? |
| 5 | Does a known-bad trace fail and generate an evidence ID? |
| 6 | Does the expected run fit the qualified resource budget? |

### 7.8 Testcase structure, randomization and self-checking
Select one profile and one seed, log both, then replay from the exact retained values. Use self-check comparisons during simulation or deterministic reconciliation at run completion before declaring pass. An absent comparison fails the evidence obligation.

## 8. How correctness is ensured

### 8.1 Oracles

| Oracle | Source | What it reads | What it detects | What it cannot detect |
|---|---|---|---|---|
| ISA predictor | HDS §§9–12 | ROM and specified environment events | Effect, trap or PC mismatch | Unobserved timing and analogue faults |
| APB checker | REF-001 and HDS §6.2 | Sampled APB4 ports | Illegal setup/access/completion | Internal retirement unless correlated with scoreboard |
| ROM/clock monitor | HDS fetch/reset contract | Request, response epoch and reset/IRQ edges | Incorrect sequence and stale response effects | Macro physical timing |

### 8.2 Qualification of oracles

| Oracle part | Qualification | Status |
|---|---|---|
| Predictor | Known-answer suite including exact decode of all 16 encodings | 6/6 pass in build/dv-oracle-qualification/isa_model.log |
| Scoreboard and checker | Known-answer and injected missing, stale, changed and out-of-order records | 6/6 pass in build/dv-oracle-qualification/checkers.log |
| Observed APB projection | Compare frozen T01–T03 reset epochs against independent instruction predictions without using observed data to compute the expectations | 3 transfers matched, 4 injected trace faults detected. build/dv-oracle-qualification/pilot_trace.json |

### 8.3 Allowance rule
Record deliberate faults by test, channel and edge interval. Suppress only the narrowly applicable stimulus-validity predicate; preserve all DUT behavior and end-to-end checks.

### 8.4 Pass rule
Require successful compilation, non-timeout simulation, zero unexpected comparison/ assertion errors, all mandatory checkpoints reached and reconciled, and complete receipts. Missing activities or traces produce an explicit non-passing result.

### 8.5 Evidence and reproducibility
Retain recipe, source hashes, exact flags, configuration, seed, vectors, assertions, simulator logs, coverage data, risk-ranked waveforms and resource usage. The pilot recompiled retained inputs in a fresh directory and reproduced APB samples, checker verdict and raw normalized coverage points. See build/dv-pilot-cold-replay/replay_comparison.json.

### 8.6 Fail-before / pass-after
No defect fix is authorized in this issue. A verified defect will reference the unified bug register and a failure reproduction on the frozen baseline.

### 8.7 Residual risk
Finite stimulus and input observation can miss unseen architectural effects, analog behavior and ASIC timing. Tool probes and historical regression pass records do not establish this campaign’s coverage.

### 8.8 Assertions and checkers

| Checker | Bind target | Assertion IDs | Requirement | Reset/disable | Hit count method |
|---|---|---|---|---|---|
| apb_checker | mrv_apb_monitor bound to public m_vlsit_mrv_cpu ports | A_APB_SETUP, A_APB_HOLD, A_APB_STROBE, A_APB_COMPLETE, A_APB_WAIT, A_APB_RESET_CANCEL | REQ-APB-001/002/003, REQ-RESET-001 | Sampled reset cancels in-flight command | Observed hit counts in §11 |
| pin_monitor | ROM and fault port observation | A_ROM_EPOCH, A_FAULT_HOLD | REQ-ROM-002/REQ-FAULT-001 | Restart trace epoch on reset; required reset checks explicit | Count qualified request, discard, halt and reset observations |

An unexercised applicable checker is recorded as a gap or failure; it never earns coverage credit.

### 8.9 Scoreboard and reference model

| Scoreboard | Compared records | Matching rule | End-of-test check |
|---|---|---|---|
| Architectural | Independent model vs observed effect/trap stream | In order by profile, reset epoch, architectural sequence and event class | Queues empty; no missing checkpoints, extra observations or errors |
| Peripheral | Predicted APB command stream vs passive pin sample | In order by epoch and qualified transfer index | All expected requests matched, zero pending response and zero unexpected commands |

## 9. Test inventory

| Test family | Credited / planned bins | Result |
|---|---:|---|
| control_flow | 5/5 | Measured pass |
| reset_collision | 5/5 | Measured pass |
| error_halt | 2/2 | Measured pass |
| macro_irq | 4/4 | Measured pass |
| nested_irq | 2/2 | Measured pass |
| timer_wfi | 3/3 | Measured pass |
| isa_faults | 3/3 | Measured pass |
| legal_bus_fuzz | 3/3 | Measured pass |
| configuration | 2/2 | Measured pass |
| reference_equivalence | 4/4 | Measured pass |

## 10. Results

### 10.1 Summary

| Campaign | Results | Evidence |
|---|---|---|
| Primary RTL | 14/14 profiles, 42 serial profile/seed runs passed | build/dv-g3-campaign-v1/campaign_result.json and per-run simulation.log |
| Invalid configuration elaboration | 6/6 rejected as expected | build/dv-g3-campaign-v1/illegal_results.json |
| Timer parameter boundaries | 6/6 runs passed | build/dv-g3-campaign-v1/timer-W1-D800/seed-11/simulation.log and sibling timer profiles |
| Architecture and APB comparison | All retained primary passes include checked architectural T02/T14 traces and independent bus command reconciliation | build/dv-g3-campaign-v1/checkpoint_receipts.json |
| Max sampled process-tree working set | 644,161,536 bytes, sampled at approximately 1 s | build/dv-g3-campaign-v1/steps.json |
| Smallest sampled host available RAM | 1,015,726,080 bytes, retaining interrupted attempt evidence | build/dv-g3-campaign-v1/steps.json |
| Interrupted attempts | 2 launched subprocesses stopped by a resource or timeout guard; original logs retained | build/dv-g3-campaign-v1/steps.json |
| Output size | 429,979,826 bytes at campaign completion, before outcome reports | build/dv-g3-campaign-v1/campaign_result.json |

### 10.2 Failing tests and coverage gaps

No uncredited functional bin.

The independent architecture comparison spans all 16 supported encodings through T02 and T14. APB delay trials use seeds 11, 29 and 73 with explicitly checked setup, stability and ordered completion. Primary profiles use timer width 3 and divider 2 for directed stress. The six supplemental profiles verify the HDS width and divider boundaries separately. The nested admission test reaches the configured depth limit; extreme IRQ input counts are outside these recorded simulations.

## 11. Coverage and assertion status

| Metric | Hit / total | Coverage | Status |
|---|---:|---:|---|
| Functional | 33/33 | 100.00% | PASS |
| Line, raw | 67/71 | 94.37% | Below 95% (retained for audit) |
| Line, after four G5 exclusions | 67/67 | 100.00% | PASS |
| Branch | 133/136 | 97.79% | PASS |
| expr | 4393/4821 | 91.12% | Reporting only |
| toggle | 13773/18536 | 74.30% | Reporting only |

**Closure status.** The three campaign targets pass with the four approved line exclusions applied. Raw line coverage remains 94.37%. Functional credit requires all checkpoints of each vplan row in the same passing seed for each applicable profile. Code coverage is a union of stable native RTL points over the 14 primary profiles, with implementation source, location, outcome, span and hierarchy retained. The raw totals have no exclusions. Timer boundary runs are reported separately. The physical 800 MHz target lies outside this simulation.

| Profile | Line points | Branch points |
|---|---:|---:|
| S1-B0-R0 | 55/58 (94.83%) | 104/110 (94.55%) |
| S1-B1-R0 | 55/58 (94.83%) | 104/110 (94.55%) |
| S2-B0-R0 | 59/66 (89.39%) | 115/124 (92.74%) |
| S2-B0-R1 | 60/67 (89.55%) | 117/126 (92.86%) |
| S2-B1-R0 | 59/66 (89.39%) | 115/124 (92.74%) |
| S2-B1-R1 | 60/67 (89.55%) | 117/126 (92.86%) |
| S3-B0-R0 | 60/66 (90.91%) | 117/126 (92.86%) |
| S3-B0-R1 | 61/67 (91.04%) | 119/128 (92.97%) |
| S3-B1-R0 | 60/66 (90.91%) | 117/126 (92.86%) |
| S3-B1-R1 | 61/67 (91.04%) | 119/128 (92.97%) |
| S4-B0-R0 | 64/68 (94.12%) | 117/126 (92.86%) |
| S4-B0-R1 | 65/69 (94.20%) | 119/128 (92.97%) |
| S4-B1-R0 | 64/68 (94.12%) | 117/126 (92.86%) |
| S4-B1-R1 | 65/69 (94.20%) | 119/128 (92.97%) |

Per-instance counts are retained in build/dv-g3-campaign-v1/coverage_closure.json. No FSM points were emitted if the metric is absent. All code zero-hit points are preserved in merged_points.json. Reachability induction passed in 14/14 profiles. See build/dv-g3-coverage-proofs/proof_summary.json. G5 approved exactly four line-point exclusions. Raw coverage data remains available unchanged.

### 11.1 Reachability and G5-approved exclusions

| Approved line point | Requirement | Why unreachable after reset | Evidence | Alternative coverage |
|---|---|---|---|---|
| rtl/csr/m_vlsit_csr_mrv_cpu.sv:385 | REQ-APB-001, REQ-TMR-001 | The captured CSR address is in 0x0/0x4/0x8/0xc, which the read mux enumerates. | p_csr_address | T08 and timer boundary runs cover mapped local transactions. |
| rtl/m_vlsit_mrv_cpu.sv:917 | REQ-ISA-001, REQ-APB-001 | Every saved bus address is word-aligned. The local guard enumerates all four aligned low nibbles. | p_word_request and p_apb_address | Misaligned-word trap and local-MMIO access checks. |
| rtl/m_vlsit_mrv_cpu.sv:948 | REQ-APB-001/002/003, REQ-RESET-001 | The APB FSM resets to IDLE and does not enter its unused encoding. | p_apb_state | APB checker covers setup, waits, completion and cancellation at reset. |
| rtl/m_vlsit_mrv_cpu.sv:682 | REQ-FUNC-001, REQ-VER-001, REQ-RESET-001 | The 2-bit core state enum explicitly covers all four encodings in the case table. | Static exhaustive state-domain argument, RTL lines 168–173 and 669–682 | Retirement latency and reset checks on all four schedules. |

The project owner approved these four line points on 2026-12-14. The block verification lead owns the exclusion record. Approval expires if the frozen RTL, profile set, point identity or reset/coverage assumptions change. See the [G5 exclusion record](../../coverage/approved_line_exclusions.json). No other metric or point was excluded.

| APB checker | Profile/seed-qualified events |
|---|---:|
| A_APB_COMPLETE | 504 |
| A_APB_HOLD | 2380 |
| A_APB_RESET_CANCEL | 42 |
| A_APB_SETUP | 546 |
| A_APB_STROBE | 2926 |
| A_APB_WAIT | 1876 |

Captured 10 sampled priority windows. See build/dv-g3-priority-waves/wave_index.json. Named waveform review remains pending.

## 12. Known gaps

### 12.1 Inconsistencies

1. The older pilot exercised one profile as one deterministic simulation. Its raw point totals cannot be substituted for this independently graded campaign.

### 12.2 Gaps of the method

| Gap | Effect |
|---|---|
| No ASIC timing or netlist campaign in this scope | No claim about target clock closure or mapped equivalence |
| Sampled working set | Short peaks between samples can go unobserved |
| Limited Python projection | T02/T14 and checked APB events are covered; full architectural trace of every scenario and realtime IRQ/timer behavior are simulation checks rather than a full independent architectural model |
| Scope of G5 approval | Four line exclusions approved. Waveform review and G6 sign-off remain pending. |

### 12.3 Trace provenance

Stable point and checkpoint identities were produced from frozen run inputs. The hash of the production top was compared before and after execution. The individual simulator/checker logs and commands are retained at build/dv-g3-campaign-v1.

## 13. Risks and recommendations

| Item | Disposition | Owner |
|---|---|---|
| Raw metric thresholds | The three campaign targets pass with the four approved line exclusions applied. Raw line coverage remains 94.37%. | Verification lead |
| Reachability of remaining RTL points | Reachability induction passed in 14/14 profiles. See build/dv-g3-coverage-proofs/proof_summary.json. G5 approved exactly four line-point exclusions. Raw coverage data remains available unchanged. | Verification lead |
| Waveform and coverage review | Captured 10 sampled priority windows. See build/dv-g3-priority-waves/wave_index.json. Named waveform review remains pending. | Verification lead |

## 14. Approval

| Issue | Reviewer | Disposition |
|---|---|---|
| G0 and G1 | User / project owner | Recorded in signoff.md |
| G3 | User / project owner | Block plan, model and one-job budget approved in chat |
| G5 | User / project owner | Approved the four line exclusions in §11.1 on 2026-12-14. Three measured targets pass after adjustment. |
| G6 | Pending | Program sign-off is outside the simulation verdict |

## Appendix A - Reproduction

Run from the repository root:

```powershell
python configurable_cpu/sim/scripts/run_coverage_campaign.py --out build/dv-campaign-replay
python configurable_cpu/sim/scripts/grade_coverage_campaign.py build/dv-campaign-replay
```

Use --resume with the same output directory after a resource stop. For the recorded full campaign commands and artifacts see build/dv-g3-campaign-v1/steps.json and build/dv-g3-campaign-v1/source_hashes.json.

