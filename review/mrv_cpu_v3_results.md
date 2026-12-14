# Configurable MRV-CPU v3 implementation and cost review

The starting RTL is the configurable variant at commit `24258e8`. The approved v3 rework affects that variant and its verification and documentation. Both historical variant trees remain available with their existing interfaces.

## Experiments and retained changes

| Experiment | Result |
|---|---|
| Fully one-hot register-file reads | Rejected. For the BIU S1 build the generic depth fell from 81 to 76 levels but total generic cell count rose from 5,717 to 6,472. M2 and M3 gained no timing advantage. |
| Smaller execution payload and one captured APB descriptor | Retained. The result, jump target and synchronous trap value share the execution value field. Store data and CSR write data share another field. The BIU supplies the fault address from the descriptor it still owns during response consumption. |
| One reused register-file read port for multi-cycle | Retained. Decode reads rs1 and Execute reads rs2 for store data and the branch comparison. S1 reads both operands together. This keeps the published schedule lengths. |
| Four-bit carry-select addition and buffered vectored IRQ carry propagation | Retained. The upper vector groups use flags prepared when mtvec is written. Directed tests exercise full-width addition, wrap, and a vectored IRQ address crossing a word-group boundary. |
| Three-source RTL | The CPU, generated same-clock CSR 1.0 and tie wrapper each occupy one file. The new top uses VLSIT integration names. The optional asynchronous generator adapter is outside the design filelist. |

## Generic synthesis

Reproduce with `python scripts/measure.py --out build/v3-metrics`. The same Yosys/slang/ABC flow measures the full flattened CPU, including CSR, timer and APB logic, with ROM storage outside the boundary. Ranges cover both fetch routes and all legal ROM timings within the named schedule.

| Schedule | Starting levels | v3 levels | Starting cells | v3 cells | Demand retirement cycles, combinational / macro |
|---|---:|---:|---:|---:|---|
| S1 | 81 | 53 | 5,705–5,717 | 5,412 | 1 / illegal |
| M2 | 51–55 | 37–38 | 5,464–5,475 | 4,918–4,931 | 2 / 3 |
| M3 | 51–55 | 36–37 | 5,418–5,438 | 5,071–5,077 | 3 / 4 |
| M4 | 51 | 31 | 5,890–5,891 | 4,931–4,932 | 4 / 5 |

M2 uses the fewest cycles and the lowest cell count among the measured multi-cycle builds. M4 has the shortest measured path. No measured profile meets the HDS limits of 25 logic levels and 2,590 cells for S1 or 20 levels and 2,664 cells for multi-cycle. The 800 MHz target requires static timing with a 1.25 ns clock, characterized ROM and target-library constraints. Generic synthesis gives no timing sign-off at 800 MHz.

## Rule and verification notes

The VLSIT rule checker reports zero errors over the three design files. It retains warnings for documentation and naming, literal style, and the integrated top containing both logic and submodule instances. The reset-only register-valid bits and APB fault latch are intentional R-100 cases per HDS M05 and §§7.3/12. The CSR generator provenance check verifies the generated CSR byte hash.

All eight historical regression runs, all 14 legal HDS builds with 14 directed cases each, and all four expected elaboration rejections passed. Verilator RTL lint passed all 14 legal builds. The HDS document checker passed all 22 sections. The functional results were collected across separate runs. Icarus on this Windows host can fail during executable generation, so a case is accepted only after a successful build and the required simulator pass marker. The native Verilator backend serves as the fallback.
