# MRV-CPU verification report

## Current coverage baseline

| Item | Result |
|---|---|
| Source | `configurable_cpu` at `8cf2a6ba9c466ad8a923ea286cd885851d5cafac` |
| Production RTL SHA-256 | `f4f5a172ab078fcee566da6b9089be6578453025162c54e081dcfaceb94ae01c` using committed LF line endings |
| Producer | Verilator 5.055 development revision `v5.054-704-g11755defc` in WSL |
| Serial campaign | 42/42 primary simulations across 14 legal profiles and seeds 11, 29 and 73. Six timer boundary simulations passed. All six invalid configurations were rejected for the expected reasons. |
| Oracles | Mandatory checkpoints all passed. Independent T02/T14 and APB command comparisons reconciled. |
| Reachability | Induction passed across all 14 legal profiles. |
| Separate regression evidence | M2 boot and both out-of-ROM trap-vector checks passed. |
| Review status | G5 coverage, priority waveform review and G6 sign-off were approved by the project owner on 2027-01-02 for `8cf2a6b`. See the [sign-off record](00_plan/signoff.md). |

The [evidence bundle](evidence/8cf2a6b/g6-evidence.zip) retains the frozen source hashes, stage commands, native merged points, per-profile and per-instance metrics, checkpoint receipts, frozen checker sources and results, proof summaries and sampled waveforms. Its SHA-256 is `4c08336cea30f19d76835e899c98acf634d53f0fb619698cc4dbc9eb68231e48`. See the [consolidated DV specification](00_plan/dv_spec.md) for the campaign design and [replay instructions](../README.md#serial-campaign--campaign-tuần-tự) for the commands.

## Raw coverage

| Metric | Hit / total | Coverage | Status |
|---|---:|---:|---|
| Functional | 33/33 | 100.00% | Pass |
| Line | 155/159 | 97.48% | Pass |
| Branch | 163/170 | 95.88% | Pass |
| Expression | 20,033/22,087 | 90.70% | Reporting only |
| Toggle | 60,147/81,532 | 73.77% | Reporting only |
| FSM state | 78/90 | 86.67% | Reporting only |
| FSM arc | 82/120 | 68.33% | Reporting only |

All three 95% targets passed with zero exclusions. The first Windows execution passed simulation. The final WSL execution enabled Verilator's separate branch instrumentation. The current and historical campaigns use different native counter sets. The December [G5 approval record](../coverage/approved_line_exclusions.json) applies to its frozen RTL snapshot, and the current denominators include every point.

## Uncovered line and branch points

| RTL point | Metrics | Technical disposition |
|---|---|---|
| CSR `103`, `104` | Branch | The CPU instantiates the CSR with `PARA_ASYNCHRONOUS=0`. |
| CSR `110` | Branch | The CPU ties CSR protection off, also confirmed by `p_protection`. |
| CSR `385` | Line and branch | `p_csr_address` proves the captured offset has an explicit read case. |
| CPU `685` | Line and branch | The case enumerates all four encodings of the two-bit core state. |
| CPU `920` | Line and branch | `p_word_request` and `p_apb_address` establish word alignment. The local guard covers every aligned offset. |
| CPU `951` | Line and branch | `p_apb_state` proves the unused APB state is unreachable after reset. |

CSR points refer to [the CSR RTL](../../rtl/csr/m_vlsit_csr_mrv_cpu.sv). CPU points refer to [the CPU RTL](../../rtl/m_vlsit_mrv_cpu.sv).

## Priority waveforms

Ten priority windows and five supplemental slices were reviewed at rising-edge resolution for `S4-B1-R1`, seed 11. All 1,452 sampled rows matched between Windows and WSL. The traces show reset winning at coincident APB completion and ROM response, sticky fault halt and reset recovery, IRQ admission after the stalled load retires, pending IRQ retention at the nesting limit, and WFI wakeup on timer expiry. The bundle includes the per-window review and the sampled signal data. The project owner approved the waveform review on 2027-01-02.

## Checkers

The evidence bundle includes the exact checker sources, a SHA-256 manifest, APB samples and checker results under `checkers/`.

| Checker | Scope and evidence |
|---|---|
| [HDS testbench and campaign checks](../tb.sv) | Checks reset, ROM fetch, APB faults, IRQs, timer behavior and instruction effects. All mandatory checkpoints passed. The [campaign checks](../env/campaign_checks.svh) and per-run receipts are included. |
| [Passive APB monitor](../env/apb_monitor.sv) and [Python protocol checker](../models/apb_checker.py) | Checks setup, stable ACCESS waits, strobes, qualified completion and reset cancellation. All 48 simulation receipts show zero errors. The 42 primary runs contain 504 monitored completions. The priority replay has its own passing receipt. |
| [Architectural model and scoreboard](../models/isa_model.py) | The [campaign grader](../scripts/grade_coverage_campaign.py) reconciled 1,218 architectural events in T02/T14 and 126 independently projected APB transfers across 42 primary runs. The scoreboard, trace qualifier and receipts are included. |
| [Reachability properties](../env/coverage_hole_properties.sv) | Induction passed on all 14 profiles for the retained properties. |
| [Priority sampler](../env/priority_wave_samples.sv) and replay checkers | The retained VCDs match the sampled signal records. Windows and WSL agreed on all 1,452 sampled rows. |

The [G5 and G6 records](00_plan/signoff.md) document the project owner's decisions and the approved scope.
