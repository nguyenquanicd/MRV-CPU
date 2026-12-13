# MRV-CPU three-variant implementation plan v2

Status: approved by the designer. This plan replaces the incremental implementation in [plan v1](mrv_cpu_rtl_plan_v1.md). The integration target is local `main`, with `19ceee0` as the starting revision. The new implementation uses [HDS v0.8](../docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md). The historical variants use the specifications and simulation sources from their respective Git commits. See the [implementation review](mrv_cpu_v2_results.md) for validation results and outstanding production work.

## Repository layout

| Directory | Source | Scope |
|---|---|---|
| `single_cycle/` | `eea0028`, the first parent of merge `19ceee0` | Separate single-cycle RTL, original software-visible behavior and existing tests. Apply verified fixes and improvements that preserve timing and compatibility outside the identified defect. |
| `multi_cycle/` | `8a8eda6`, the second parent of merge `19ceee0` | Separate four-phase multi-cycle RTL and its existing tests. Apply verified fixes under the same compatibility criteria. |
| `configurable_cpu/` | HDS v0.8 | New synthesizable RTL, a dependent filelist, ROM models, generated CSR logic, verification and synthesis entry points. Develop from the HDS. The historical RTL provides comparison data and review evidence. |

Each variant owns its RTL, simulation entry points and filelist, so a build selects one definition of `m_vlsit_mrv_cpu`. Reorganize the root flows and README to select a variant explicitly. Preserve the merged implementation in Git history at `19ceee0`. Record separate commits for baseline import, legacy fixes, new implementation and final validation. Integrate the validated commits into local `main`.

## Legacy review findings

These findings are from source inspection and need directed simulation before acceptance of a fix. The historical variants retain their instruction and interrupt contracts.

| ID | Variant | Finding and source | Proposed fix and proof |
|---|---|---|---|
| LEG-001 | Single-cycle | The interrupt substitutes a synthetic instruction for only one cycle. During an APB wait, the PC is held and that edge can be lost. The same substitution changes the request decode before the active transfer has finished. See `eea0028:rtl/m_vlsit_mrv_cpu.sv:83`, `:93` and `eea0028:rtl/m_vlsit_mrv_cpu_ctrl.sv:58`. | Latch a pending IRQ and admit it when the active instruction has completed. Verify load and store wait states, one APB transfer, one IRQ entry and correct resume PC. |
| LEG-002 | Single-cycle | Load write enable comes from opcode decode even while APB is stalled. The register can receive stale BIU data before completion. See `eea0028:rtl/m_vlsit_mrv_cpu.sv:109` and `eea0028:rtl/m_vlsit_mrv_cpu_ctrl.sv:64`. | Gate register commit on completion. Check that the destination retains its previous value throughout a multi-cycle wait and changes only once. |
| LEG-003 | Both | The legacy ISA documents word-aligned JALR targets. The single-cycle next-PC mux and the multi-cycle EX stage pass the unmasked result. See `eea0028:rtl/m_vlsit_mrv_cpu.sv:83` and `8a8eda6:rtl/m_vlsit_mrv_cpu_multicycle_reg.sv:156`. | Apply the documented legacy mask to JALR only. Verify jump target and link value with nonzero low target bits. The new HDS uses its own JALR alignment and trap rules. |
| LEG-004 | Both | The shared legacy BIU reloads command fields whenever a live request is asserted and uses the live read direction at response capture. See `8a8eda6:rtl/m_vlsit_mrv_cpu_biu.sv:104` and `:149`, present in both revisions. | Capture the descriptor once at request acceptance and use that descriptor through completion. Test stable SETUP/ACCESS fields and back-to-back transactions. Isolate this change from any timing optimization. |

Review each historical variant for additional defects using its own programs and directed tests. Before accepting an optimization, compare retirement order, APB traffic, valid interrupt behavior, stage counts and the generic timing and cell reports. A change to ports, firmware ABI or documented cycle count requires a scope decision.

## New implementation

| Block | Interface and responsibility |
|---|---|
| `m_vlsit_mrv_cpu` | Top-level clock/reset, interrupt vector, ROM request/address/data, APB4 request/response and sticky fault. Static parameters select scheduler, fetch route, ROM timing, interrupt count and timer width. |
| `m_vlsit_mrv_cpu_core` | One scheduler and execution datapath. Owns instruction retirement, PC, machine trap state and interrupt admission. Uses matched instruction and BIU data responses. |
| `m_vlsit_mrv_cpu_imem` | One ROM adapter in the selected hierarchy branch. Combinational qualification or a single outstanding macro response, with reset/redirect discard. |
| `m_vlsit_mrv_cpu_ctrl`, `m_vlsit_mrv_cpu_alu`, `m_vlsit_mrv_cpu_regfile`, immediate and compare logic | Exact 16-encoding decode, legal register and alignment checks, shared arithmetic and 16 architectural register addresses. Verify unsupported encodings before architectural effects. Implement these blocks in the new variant source tree. |
| `m_vlsit_mrv_cpu_biu` and generated CSR integration | Separate instruction and data paths. The APB4 phase machine uses IDLE, SETUP and ACCESS with registered response handoff. Local decode provides the timer and interrupt window. The Core consumes `PSLVERR` as the HDS reset-only halt. |

Implement leaf modules first, then the Core and integration. Enforce all 14 legal configurations. Reject S1 with macro ROM on both fetch routes. Validate cold boot, redirects, IRQ entry/return, reset and IRQ collisions with macro data, timer polling and expiry, adjacent APB accesses, reset coincident with PREADY, and sticky fault recovery. Check the scheduled cycle counts and use the HDS waveforms as interface references. Measure matched generic depth and area for both the new and historical variants. The 800 MHz decision uses characterized timing at a 1.25 ns period.

The repository has a CSR generator and the HDS workbook. The recommended starting version is the workbook's 1.0. The available `common_rtl` scan found no candidate modules. Keep the first new build independent of an unverified library while retaining the HDS module boundaries.

## Proposed closure of production dependencies

- DEC-004/005: Use the hierarchy and port groups above, and retain the registered APB response handoff described in the HDS.
- DEC-003: Use a fixed-latency simulation ROM model. Take the production ROM window and macro binding from explicit integration parameters and platform files. Proposed invalid instruction fetch behavior is a synchronous instruction access fault before selecting a ROM word. Confirm the fault rule before implementing that case.
- DEC-008/010: Require explicit SoC integration values for APB protection attributes and the local memory-mapped register base. Use independently named fixture values in simulation. Generate CSR version 1.0 from the HDS workbook unless the designer selects a different version.
- DEC-006: Use the HDS pending and edge-capture behavior for functional simulation. Production IRQ pulse-width constraints, reset-domain integration, macro characterization and physical timing sign-off require the platform inputs.

The two original variants were imported into independent trees. The three implementations and the common verification entry points are delivered on the local `main` branch.
