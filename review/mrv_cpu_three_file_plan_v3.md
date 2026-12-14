# Configurable MRV-CPU three-file plan v3

Status: approved by the designer on 2026-12-14. Scope is the `configurable_cpu/` variant. The approved HDS remains the behavioral contract. The RTL rework uses the measured optimization candidate as its source baseline and retains CSR version 1.0.

## Production filelist

| RTL source | Module | Responsibility |
|---|---|---|
| `configurable_cpu/rtl/m_vlsit_mrv_cpu.sv` | `m_vlsit_mrv_cpu` | CPU scheduler and datapath, register file, decode, ALU, machine CSRs, interrupt controller, timer, ROM adapter and APB4 BIU. Keep named generate branches for the two statically selected fetch routes and the execution schedules. Keep separate labeled processes for instruction admission, execute, retirement, APB phase and local timer. |
| `configurable_cpu/rtl/csr/m_vlsit_csr_mrv_cpu.sv` | `m_vlsit_csr_mrv_cpu` | CSR generated from the existing workbook. Fix its instantiated configuration to the same-clock front end. The asynchronous synchronizer does not belong to the CPU filelist. Preserve the generated text and manifest provenance. |
| `configurable_cpu/rtl/m_vlsit_tie.sv` | `m_vlsit_tie` | One version tie instance with the workbook version 1.0 in one 32-bit local parameter. Use a technology-neutral model for verification and the appropriate library mapping for production. Library cells are integration inputs. |

Each file has exactly one module. Use module-local types and packed ports. Remove the design package by moving the instruction encodings and stage payload types into the CPU module. Move combinational leaf logic into the CPU module and preserve checks for instruction legality, JALR alignment, stale ROM response, APB transfer ownership and reset priorities. This keeps the maximum at three design files rather than placing multiple modules inside one file.

## Interface migration

Use `i_clk_core`, `i_rst_n_core` and `i_int_ext` for clock, reset and interrupt. Use the APB signal names with the `i_apb_` and `o_apb_` prefixes and name the fault status `o_sts_fault`. Update partner ports, simulation harnesses, timing constraints, diagrams and the HDS port table together. Preserve parameter names and use the VLSIT 32-bit parameter declaration form, with elaboration checks preserving the supported values. Neither historical CPU variant changes.

Keep synchronous reset semantics and the registered APB completion handoff. Keep the existing timer, 16 encodings, nested-interrupt and ROM contracts. Keep the two nominal multi-cycle stages as the shortest legal multi-cycle schedule, with the macro adding its specified interval. A change that adds architecturally visible cycles or modifies register-map behavior needs a separate decision.

## Verification and synthesis

1. Record optimized pre-merge and post-merge measurements for each legal schedule and both ROM routes. Keep the 51-level legacy S1 and 32-level legacy multi-cycle reference netlists for comparison.
2. Check the CPU RTL and the generated CSR using the VLSIT checker and lint. Treat diagnostics from the generated block at workbook or generator level. Do not edit generated RTL to clear them. Report any remaining finding by rule ID. Verify exactly three SystemVerilog design sources, exactly three module declarations, no package, and no elaborated dependency on the asynchronous CSR adapter.
3. Run the full regression with all 14 supported route/timing combinations and the illegal-configuration checks. Check retirement latency, both ROM models, APB pending/error behavior, IRQ priority and nesting, timer, indexed bit operations, arithmetic and vectored address carries.
4. Measure cell counts and longest generic combinational paths with the same Yosys/slang/ABC flow. Check S1 against 25 levels and 2,590 cells, and multi-cycle against 20 levels and 2,664 cells. Where more than one qualifying schedule exists, select the shortest. Mark 800 MHz as pending until static timing evidence exists for the target library, ROM and SoC constraints.
