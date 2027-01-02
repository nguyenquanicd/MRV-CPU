# MRV-CPU Overall Specification

## Purpose and integration

MRV-CPU is a minimal 32-bit CPU for power, clock and reset management. At power-on, it runs a fixed sequence from on-chip ROM and configures SoC control registers over APB. During operation, the same firmware can poll status, handle control interrupts and run startup, shutdown or recovery sequences. The configurable core supplies a hardware countdown timer for delay and timeout routines. Power switches, clock controls and reset generators belong to the addressed peripherals.

Each directory builds a separate variant with the top module `m_vlsit_mrv_cpu`. Use one filelist per build and bind its instruction interface to on-chip ROM. The two historical cores expect combinational instruction data and expose an APB3-style data interface without an error input. The configurable CPU uses APB4, 16 general-purpose registers (including x0), and 16 selected RISC-V instruction encodings. The two historical cores have 32 register addresses and 13 documented instruction encodings each. Firmware must target the specific instruction subset and register range.

| Variant | Execution and control features | Integration reference |
|---|---|---|
| `single_cycle` | One cycle for non-memory instructions, one external IRQ, fixed vector and x1 return address | [Legacy single-cycle specification](../single_cycle/docs/MRV-CPU-SPEC.md) |
| `multi_cycle` | Four sequential states, IF → ID → EX → MEM, one external IRQ, fixed vector and x1 return address | [Legacy multi-cycle specification](../multi_cycle/docs/MRV-CPU-SPEC.md) |
| `configurable_cpu` | One RTL core with S1/M2/M3/M4 schedules, APB4, machine traps, configurable nested IRQs and local timer | [HDS v0.9](VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md) |

For `configurable_cpu`, set `PARA_MULTI_CYCLE=0` for S1. Set `PARA_MULTI_CYCLE=1` and `PARA_MULTI_CYCLES=2/3/4` for M2/M3/M4. Set `PARA_FETCH_VIA_BIU=0` for direct ROM or `1` for the dedicated BIU instruction lane. The BIU remains the APB4 data requester with either setting. Set `PARA_ROM_SYNC=0` for combinational ROM or `1` for the fixed-latency synchronous macro interface. Macro timing is legal in M2–M4 on both routes. S1 accepts only combinational ROM. Reset code and every handler use the same configured instruction path.

`PARA_IRQ_NUM` sets the number of external sources (1–8) and `PARA_IRQ_NEST_DEPTH` sets the supported admission depth (up to four and bounded by the number of configured sources, including the timer if enabled). `PARA_TIMER_W` sets the timer width (1–32 bits), `PARA_TIMER_DIV` sets core cycles per timer tick, and `PARA_TIMER_IRQ_EN` enables the timer as an IRQ source. A command with nonzero truncated count N expires N × `PARA_TIMER_DIV` clocks after the edge that loads the counter, if it runs without reset, cancellation or reprogramming. A zero count cancels the timer. Firmware reaches the timer and IRQ window through aligned local MMIO. A timer expiry can wake firmware and cannot terminate an APB transfer waiting for PREADY.

## Measured generic size and depth

These results use the reviewed legacy RTL and the optimized three-file configurable RTL. The synthesis flow flattens the CPU with Yosys/slang, maps it with `abc -g simple`, counts generic cells with `stat` and reports the longest topological path with `ltp -noff`. Configurable builds use the default four external IRQs, nesting depth of two, 20-bit timer with divider 800 and timer IRQ enabled. Cell counts include combinational and sequential CPU logic, including its register file and BIU, plus the configurable core's CSR, timer and IRQ logic. Instruction ROM storage and external peripherals lie outside the measurement boundary. ASIC area, NAND2 gate equivalents, path delay and setup/hold slack are unmeasured.

| Variant / schedule | ROM | Fetch route | Fetch cycles | Non-memory cycles | Generic cells | Logic levels |
|---|---|---|---:|---:|---:|---:|
| Legacy single-cycle | Combinational | Direct | 1 | 1 | 5,164 | 85 |
| Legacy multi-cycle | Combinational | Direct | 1 | 4 | 5,279 | 71 |
| S1 | Combinational | Direct or BIU | 1 | 1 | 5,295 | 30 |
| M2 | Combinational | Direct or BIU | 1 | 2 | 4,895 | 29 |
| M2 | Macro | Direct or BIU | 2 | 3 | 4,899 | 28 |
| M3 | Combinational | Direct or BIU | 1 | 3 | 4,978 | 25 |
| M3 | Macro | Direct or BIU | 2 | 4 | 4,979 | 25 |
| M4 | Combinational | Direct or BIU | 1 | 4 | 5,141 | 21 |
| M4 | Macro | Direct or BIU | 2 | 5 | 5,144 | 21 |

Each “Direct or BIU” row represents two separately synthesized profiles with identical reported counts and depth. Direct and BIU paths have the same cycle count. The external ROM and its routing contribute to the integrated fetch path. The M2 rows use the [rerun at `0c87529`](M2-SYNTHESIS-REPORT.md), which verified the deepest mapped path from core state Q through register-file read, branch comparison and commit logic to core state D. The other rows retain their published measurements.

The comparison below retains the historical v3 and optimized reference measurements and their original cell-change percentages.

| Schedule | v3 reference, cells / levels | Optimized reference, cells / levels | Cell change |
|---|---:|---:|---:|
| S1 C | 5,412 / 53 | 5,295 / 30 | −2.2% |
| M2 C / M | 4,931 / 37 · 4,918 / 38 | 4,855 / 29 · 4,858 / 29 | −1.5% / −1.2% |
| M3 C / M | 5,071 / 36 · 5,077 / 37 | 4,978 / 25 · 4,979 / 25 | −1.8% / −1.9% |
| M4 C / M | 4,932 / 31 · 4,931 / 31 | 5,141 / 21 · 5,144 / 21 | +4.2% / +4.3% |

S1 drops from 53 to 30 levels (43.4%) against the preceding v3 implementation and from 51 to 30 (41.2%) against the HDS compact reference. The HDS limit is 25. M4 is one level above the 20-level multi-cycle limit. M2 gives the minimum multi-cycle latency and uses 4,895 generic cells at 29 levels with combinational ROM or 4,899 generic cells at 28 levels with synchronous macro timing. No current multi-cycle schedule meets the depth limit. The HDS cell ceilings are 2,590 for S1 and 2,664 for multi-cycle, based on a 30% reduction from their matching compact references. Those ceilings remain unmet. The **800 MHz (1.25 ns)** target requires signed-off ASIC static timing analysis with the target library, characterized ROM and SoC constraints. The [ASIC sign-off input checklist](ASIC-800MHZ-SIGNOFF-INPUTS.md) specifies the required views, constraints and extracted-design inputs. See the [previous v3 measurements](../review/mrv_cpu_v3_results.md) and the [compact reference measurements](timing-modes.md).

RTL changes include direct instruction enables, short independent alignment checks, grouped carry lookahead, and IRQ vector offsets calculated in parallel with priority selection. The register file clears its data on sampled reset, removing validity selection from the read path. M3 and M4 read the first operand at instruction acceptance and the second during decode. M4 stores byte comparisons and resolves the branch in Commit. The instruction, APB and IRQ cycle counts below still apply.

Reproduce the measurement matrix from the repository root with `python scripts/measure.py --out build/metrics`.

## Instruction cycle counts

Count from the first cycle in which the instruction can start fetching, with no older APB transfer, accepted interrupt, reset or halt blocking it. Count the cycle ending on the edge that commits the result or switches to a target PC. Fetch is included. A legal conditional branch takes the same number of cycles whether taken or untaken. The next instruction uses the same table for its own fetch through retirement.

**C** means combinational ROM. **M** means synchronous ROM macro. Each pair is **C / M**. **W** is the number of selected external APB ACCESS cycles sampled with PREADY low before the completion edge. A device that holds PREADY low indefinitely provides no finite completion bound. A dash indicates an instruction or configuration outside the specified subset.

| Instruction / access | Legacy single | Legacy multi | S1 C | M2 C / M | M3 C / M | M4 C / M |
|---|---:|---:|---:|---:|---:|---:|
| `ADD` | 1 | 4 | — | — | — | — |
| `SUB` | 1 | 4 | — | — | — | — |
| `AND` | 1 | 4 | — | — | — | — |
| `OR` | 1 | 4 | — | — | — | — |
| `ADDI` | 1 | 4 | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `ANDI` | 1 | 4 | — | — | — | — |
| `ORI` | 1 | 4 | — | — | — | — |
| `LUI` | 1 | 4 | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `LW` external APB | 4 + W | 7 + W | 4 + W | 5 + W / 6 + W | 6 + W / 7 + W | 7 + W / 8 + W |
| `SW` external APB | 4 + W | 7 + W | 4 + W | 5 + W / 6 + W | 6 + W / 7 + W | 7 + W / 8 + W |
| `LW` valid local MMIO | — | — | 5 | 6 / 7 | 7 / 8 | 8 / 9 |
| `SW` valid local MMIO | — | — | 5 | 6 / 7 | 7 / 8 | 8 / 9 |
| `BEQ` | 1 | 4 | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `BNE` | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `JAL` | 1 | 4 | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `JALR` | 1 | 4 | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `BSETI` | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `BCLRI` | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `BEXTI` | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `CSRRW` | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `CSRRS` | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `CSRRC` | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `MRET` | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| `WFI` retirement and park | — | — | 1 | 2 / 3 | 3 / 4 | 4 / 5 |

`CSRRW`, `CSRRS` and `CSRRC` access machine CSRs in the core. The generated local MMIO CSR block, version 1.0, serves the timer and IRQ window with `LW` and `SW`. Its synchronous handshake adds four cycles to the non-memory latency for a valid local access. External APB adds three cycles at zero wait. The APB requester captures the command, runs SETUP and ACCESS, then the core consumes the completion at the next edge. Firmware park time after `WFI` depends on when a locally enabled source becomes pending.

## IRQ and exception timing

### Interrupt entry and return

An eligible IRQ is a pending source the core may accept under its current enable, priority and nesting state. Measure entry from the first **available** fetch cycle with the IRQ already eligible, through the edge that redirects the PC and saves the return address. The table gives first retirement for an ordinary non-memory instruction at the vector, including its own fetch. A vector stub, extra context handling or an APB access contributes its own instruction latency.

| Profile | Eligible fetch slot → vector PC | Vector PC → first ordinary retirement | Eligible fetch slot → first ordinary retirement | Return instruction |
|---|---:|---:|---:|---|
| Legacy single | 1 | 1 | 2 | `JALR` via x1, 1 cycle |
| Legacy multi | 4 | 4 | 8 | `JALR` via x1, 4 cycles |
| S1 C | 1 | 1 | 2 | `MRET`, 1 cycle |
| M2 C / M | 1 | 2 / 3 | 3 / 4 | `MRET`, 2 / 3 cycles |
| M3 C / M | 1 | 3 / 4 | 4 / 5 | `MRET`, 3 / 4 cycles |
| M4 C / M | 1 | 4 / 5 | 5 / 6 | `MRET`, 4 / 5 cycles |

On all three variants, an external IRQ pin passes through two sampling flops and rising-edge detection before the pending bit is latched. If E1 captures a new high, E2 transfers the sample to the second flop and E3 sets pending. E4 is the earliest possible take edge for legacy single or configurable, three periods after E1. Legacy multi accepts the pending request in IF no earlier than E4 and redirects in MEM no earlier than E7, six periods after E1. Pin transition timing also includes its phase relative to E1. The legacy interrupt mechanism saves PC in x1 and has no hardware context stack or nesting controls.

For the configurable CPU, a request waits for an eligible fetch slot if an instruction is already executing or an APB transfer is outstanding. At a fetch boundary a taken IRQ wins over a coincident ROM macro response, discards the old word and starts handler fetch in the next cycle. An enabled timer source is pending as soon as the expiry flag registers. It skips the external pin synchronizer and can enter on the next edge at an available fetch slot. If the core is parked in `WFI`, it first spends one cycle clearing the park state once a locally enabled pending bit is visible. It then vectors if eligible or resumes at the next instruction when global interrupt enable or the admission window blocks entry. In a nested handler, software saves and restores machine trap context and programs the admission window before re-enabling higher-priority interrupts. IRQs can remain deferred by masking, the priority floor, nesting limits or an APB transfer with no completion.

To budget full service time from an eligible fetch slot, add vector entry, every executed handler instruction including the return, and any intervening waits or nested service. Add the resumed instruction's fetch and execution cycles if the endpoint is its retirement.

### Synchronous traps and external APB fault

The legacy cores provide no architectural synchronous exception entry or `PSLVERR` handling. Their behavior for illegal instructions and unaligned memory accesses is outside the documented contract.

For the configurable core, the following cycle counts start at the faulting instruction's first available fetch cycle and end at the PC redirect or halt edge. For a fault detected before a ROM request, the count starts at the first available fetch check. Synchronous traps redirect to `mtvec.BASE` even when vectored IRQ mode is enabled. Add the handler's instruction cycles from the instruction table to obtain time to its first retirement.

| Event | Result | S1 C | M2 C / M | M3 C / M | M4 C / M |
|---|---|---:|---:|---:|---:|
| Misaligned fetch PC or PC outside ROM | Trap cause 0 or 1 at the fetch check, no ROM request | 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| Misaligned target of taken branch, `JAL` or `JALR` | Trap cause 0, no link write | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| Illegal instruction or illegal CSR access | Trap cause 2 | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| Misaligned `LW` or `SW` | Trap cause 4 or 6, no APB transfer | 1 | 2 / 3 | 3 / 4 | 4 / 5 |
| Rejected local MMIO `LW` or `SW` | Trap cause 5 or 7, no external APB transfer | 4 | 5 / 6 | 6 / 7 | 7 / 8 |
| External APB `PSLVERR` on completion | Hold the faulting PC and assert `o_sts_fault` | 4 + W | 5 + W / 6 + W | 6 + W / 7 + W | 7 + W / 8 + W |

The external APB error is captured with PREADY in ACCESS. On the following edge the core halts at the faulting instruction without retirement or vectoring. The halt blocks further instruction fetch and interrupt entry until a clock edge samples active reset. Reset wins over IRQ entry and coincident APB or ROM completion. The previous ROM response cannot retire after reset.

The cycle counts use the RTL state transitions and directed simulation of external APB with two wait edges, local MMIO success and rejection, and pre-request ROM bounds failure. See the [verification specification](../configurable_cpu/sim/dv_spec.md) for the remaining interrupt, reset, ROM and APB cases, and the [HDS](VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md) for cycle-by-cycle FSM and waveform diagrams.
