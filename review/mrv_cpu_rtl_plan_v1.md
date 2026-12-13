# MRV-CPU RTL implementation plan v1

Status: pending approval. Baseline: `main` at `19ceee0`. Target contract: [HDS v0.8](../docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md). This plan covers the first fetch and scheduling phase of the HDS implementation.

## Baseline

- The [CPU top](../rtl/m_vlsit_mrv_cpu.sv#L10) holds the program counter, interrupt logic and execution datapath. The multi-cycle branch has four fixed states. The instruction port supplies a word directly, without a request or a response qualification.
- The [BIU](../rtl/m_vlsit_mrv_cpu_biu.sv#L10) handles the data-side APB interface. Its four encoded phases include DONE. It has no ROM lane or APB4 error input.
- The [simulation instruction memory](../sim/lib/imem.sv#L5) reads combinationally. The production macro and matching timing views remain open in HDS DEC-003.
- The current single interrupt input and decoder predate the nested interrupts, timer and 16-instruction production profile in the HDS. Existing behavior in these areas is the reference for change isolation during this first phase.

## Proposed edits

| File or group | Proposed change |
|---|---|
| `rtl/m_vlsit_mrv_cpu.sv` | Add `PARA_MULTI_CYCLES`, `PARA_FETCH_VIA_BIU` and `PARA_ROM_SYNC`. Reject S1 with synchronous ROM and active multi-cycle counts outside 2–4. Qualify instruction acceptance. Partition the existing single execution datapath across the selected schedule and hold at the fetch boundary until the selected path supplies a current word. |
| `rtl/m_vlsit_mrv_cpu_biu.sv` | Add the elaboration-selected ROM lane with a Core-side request and qualified response interface. Retain the data handshake and current data-side protocol as regression references for this phase. |
| New `rtl/m_vlsit_mrv_cpu_imem.sv` and `rtl/filelist.f` | Reuse one adapter implementation under the selected parent, BIU or CPU top. The combinational profile qualifies the word in the request interval. The fixed-latency macro profile tracks one pending association and suppresses responses invalidated by reset or redirect. Use a simulation model of the macro response slot until DEC-003 identifies the production IP. The adapter is shared by both routes and isolates macro timing from the execution scheduler. |
| `sim/lib/` and fetch-specific regression inputs under `sim/tests/` | Exercise the configuration matrix against both ROM timing models. Compare retire order to the existing CPU for compatible programs. Extend the model interface to observe requests, accepted words and discarded responses. |

The default HDS route is BIU. Each build elaborates exactly one route and one adapter. Existing named-port combinational ROM users can continue supplying the same addressed word. The new request qualifier lets a synchronous wrapper sample the address. The base schedule and the one-interval macro overhead follow HDS §4. The phase adds no firmware instructions or software-visible registers.

DEC-003 must specify the production ROM window and invalid-fetch behavior before the production address check and macro binding can be finalized. DEC-004 must confirm any hierarchy changes outside the fetch adapter. The next implementation phases cover the 16-instruction decode, APB4 and reset-only bus fault, configurable interrupt nesting, and the internal timer. Related HDS decisions remain distinct from this phase.

## Validation after approval

1. Capture the original RTL and filelist, then record the original VLSIT rule and lint findings. Run the existing instruction and data-side regressions using `make -C sim run TEST=<name>` where their simulator is available.
2. Run the VLSIT rule checker and Verilator lint through `vlsit_rtl_check.py check rtl` and `vlsit_lint_rtl.py lint <resolved-filelist> --top m_vlsit_mrv_cpu`. Resolve the existing `MRV_CPU_HOME` filelist prefix in the validation workspace.
3. Elaborate all 14 valid combinations. Exercise both illegal S1/macro routes and representative invalid active counts below and above the legal range. A negative run passes when elaboration rejects the configuration.
4. Simulate boot fetch, steady state, control redirects, pending-only and taken interrupts, reset with a pending response, reset coincident with a response, interrupt coincident with a response, APB wait independence, stale response drain and return to progress. Compare sampled edges against HDS WF-019 through WF-022 and check the nominal counts for each supported schedule.
5. Measure generic mapped cell counts and logic levels against matching baseline settings, using the single-cycle 50% reduction and multi-cycle 20-level targets from HDS §13. The product goals of 800 MHz and at least 30% fewer resources apply to the full design. Static timing sign-off needs the production libraries, ROM characterization and physical constraints.

The change budget is two existing RTL modules, one new ROM adapter, the RTL filelist and fetch-focused simulation support. This review used source inspection only. The observed differences from the HDS are implementation gaps against the new target specification.
