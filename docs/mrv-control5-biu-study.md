# MRV-CPU Control-5 and instruction-fetch study

Research proposal, 2026-12-13. Baseline RTL: `19ceee0`. This study proposes a separate elaboration profile for the same CPU project. The [approved-in-part hardware specification](VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md) remains the source for existing decisions, including reset-only APB fault halt. The new ISA, timing assumptions and memory map below are candidates for review.

## 1. Recommended build

Use one CPU and one BIU organized as an instruction-side ROM lane and a data-side APB4 lane. The smallest build selects only the proposed five-opcode control ISA at elaboration. It contains no general-purpose register file, general 32-bit arithmetic and logic unit (ALU), RISC-V immediate generator or RISC-V decoder. Existing RISC-V ROM images are incompatible with this build and must be translated to the control ISA. A separate legacy build can retain those images where needed.

The resource target is at least 30% below the **16-register** checked-in baseline. Keep the 800 MHz target and evaluate physical timing with the actual macro and APB integration. The purpose of the added profile is smaller control logic and firmware. It is not a claim that the current implementation meets this frequency.

## 2. Instruction fetch through BIU

| Topology | Zero-wait latency boundary | Logic and integration |
|---|---|---|
| BIU ROM lane with combinational ROM | No extra staging beyond the PC-to-ROM-to-capture interval, if that path meets timing | Bypass the APB state machine; qualify the ROM word at the Core boundary |
| BIU ROM lane with synchronous ROM macro | From the edge sampling the macro address to the next eligible Core capture edge. If the Core first launches the address at E0 and the macro samples it at E1, Core capture is at E2. | One response association and optionally one buffered word. Separate the macro latency from the selected CPU schedule. |
| Fetch through the same external APB4 bus as data | At least 2 bus cycles per 1-word transfer from SETUP start to ACCESS completion, plus any wait, arbitration or response handoff | One outstanding transfer. Fetch and data traffic compete for the same bus. Useful only if the platform demands a single physical bus. |

The checked-in RTL connects PC directly to instruction memory and uses its BIU only for APB data. The proposal moves instruction request/response ownership into a BIU ROM lane, preserving a direct datapath from that lane to instruction admission. It does not route every instruction through APB SETUP/DONE. The APB minimum comes from Arm IHI 0024C section 1.1 and the SETUP/ACCESS state sequence. [Arm APB specification](https://documentation-service.arm.com/static/60d5b617677cf7536a55c273#page=12)

### ROM lane behavior and timing

1. Combinational ROM: the current aligned word index is valid for the request. The addressed word may bypass the response buffer into decode if the selected 800 MHz path meets setup. No mandatory extra adapter stage is imposed.
2. Synchronous macro: support one outstanding request and stable request/address through the macro sample edge. Associate the response with its PC and permit same-edge Core capture when valid and ready. If the Core cannot take it, hold the word and its association in a one-entry buffer.
3. Start with demand fetch. Measure a **one-word sequential look-ahead** variant only if the macro and the measured APB/firmware overlap justify it. Run it while an APB data operation waits. Flush an unused response on a branch, interrupt, reset or fault. Mark a displaced request killed until its physical response drains; do not accept a new tag that can identify a stale response. Speculative fetch performs ROM reads only and never issues an external side effect. Ibex demonstrates fetch buffering and invalidation on control transfers; its deeper buffer and throughput are not targets for this core. [Ibex fetch design](https://github.com/lowRISC/ibex/blob/master/doc/03_reference/instruction_fetch.rst)
4. For a macro, specify the actual launch edge, address setup/hold, clock-to-output, output loads and qualified capture edge using vendor functional and Liberty views. Treat direct bypass versus capture as a timing tradeoff. The comparative software metrics are boot fetch latency, instruction throughput, taken-branch/IRQ redirect penalty, and APB wait overlap. Do not infer these from the number of CPU stages alone.
5. If a shared APB4 ROM path is mandatory, evaluate a response bypass only if APB input timing supports it. Prefer pending data at the next available bus slot unless the Core cannot make progress without fetch. A 1-word buffer can hide some latency, but cannot increase the single APB bus above its serialized transfer rate. Define demand-fetch versus canceled prefetch fault handling explicitly before adopting this topology.

## 3. Five-instruction control ISA

Dedicated firmware sequences clock, reset and power through a fixed, documented always-on peripheral aperture. Nothing in the ISA forces the target to accept a write or to make a safe state transition. The actual clock/power controller validates protocol, sequencing and interlocks.

| Opcode | Instruction | Operation and APB transactions |
|---|---|---|
| 000 | `WRI reg, imm13` | One full-word write that zero-extends a 13-bit literal. Use for command values and documented write-one-to-clear IRQ acknowledgements. |
| 001 | `BIT reg, bit, value` | Write a one-hot mask to the SoC's set alias for value 1 or clear alias for value 0. Exactly one APB write, no read-modify-write. |
| 010 | `POLL reg, bit, expected, target` | One APB read, compare one selected bit. On match, fall through; on mismatch, branch to target. A target equal to this instruction polls again. Each successful APB response completes one instruction, so an interrupt can be serviced between poll iterations. |
| 011 | `JMP target` | Jump to an absolute word index within the mapped ROM. No APB access. |
| 100 | `IRET` | Return to the saved word PC and leave the interrupt service state. No APB access. Valid only in the interrupt handler. |

Encoding candidate: fixed 24-bit logical words. Bits [23:21] are the opcode. The MMIO instructions use bits [20:13] as an 8-bit word index (256 words or 1 KiB of base aperture). WRI uses [12:0] as the literal. BIT and POLL use [12:8] for the 0–31 bit index and [7] for value or expected state. POLL uses [6:0] as a signed word delta relative to the following instruction (−64 to +63 words). BIT reserves [6:0]. For up to 1,024 ROM words, JMP uses [9:0], with [20:10] reserved. IRET reserves [20:0]. Unused encodings, invalid targets and IRET outside the handler require a documented fail-stop policy before RTL. The assembler must validate all widths and branch offsets. The memory compiler may store this same logical word in a native 24-bit macro or in the low 24 bits of a 32-bit macro; the wrapper keeps one instruction per word and avoids a cross-word unpacker. Actual ROM macro area depends on available organizations. A fixed 16-bit alternative is smaller only if the product can accept a narrower aperture or omit the POLL branch displacement, and use smaller write literals. With 256 MMIO words, 32 bit positions and the expected value, POLL already needs 17 bits before the target offset. Keep 24 bits for these stated fields and reconsider 16 bits only after compiling the actual sequences.

Set/clear alias regions must be defined by the target. The BIU must use those addresses only when supported for the specified register. There is no implicit software read-modify-write on a control register. RP2040 provides a public example of hardware set/clear aliases, and Lattice provides a public example of sequencer instructions with status events and delays. These references are integration precedents and do not supply the target's register map. [RP2040 datasheet, section 2.1.2](https://datasheets.raspberrypi.org/rp2040/rp2040_datasheet.pdf#page=19) · [Lattice Power Manager programming example](https://www.latticesemi.com/-/media/LatticeSemi/Documents/UserManuals/MQ/PAC-DesignerSoftwareUserManual61.ashx?document_id=42079#page=182)

### Firmware illustration

~~~asm
boot:
    BIT   PWR_CTRL, EN_BIT, 1
power_wait:
    POLL  PWR_STATUS, GOOD_BIT, 1, power_wait
    BIT   CLK_CTRL, EN_BIT, 1
clock_wait:
    POLL  CLK_STATUS, READY_BIT, 1, clock_wait
    BIT   RST_CTRL, ASSERT_BIT, 0
idle:
    JMP   idle

irq:
    WRI   IRQ_ACK, 1
    IRET
~~~

This example uses eight logical words, **24 bytes** in a native 24-bit organization or **32 bytes** if stored in 32-bit words, before vector placement, padding, and target-specific code. The clock or reset sequence must match the platform manual. A production interrupt handler with multiple sources can use POLL conditional branches on documented status bits and write the matching acknowledgement. The example is not a production power-on sequence or a measured comparison against production firmware.

### Execution and failure limits

IRQ entry saves the next PC in a single narrow return register and sets an in-handler bit. The proposed small profile disables nesting and retains or coalesces additional edges in one pending slot. IRQ is serviced at a boundary, including between completed POLL iterations. A transfer with no PREADY remains held under APB. A matched PSLVERR retains the faulting PC, asserts o_fault, and prevents further fetch/APB/IRQ entry until reset, as already agreed.

Use POLL only on status locations that permit repeated reads without causing unintended device actions. POLL does not implement a local timeout counter. Use an existing always-on watchdog or sequencer timeout. If the peripheral requires arbitrary 32-bit literals, dynamic addresses, multi-bit comparisons, software delays or a sleep instruction, the ISA cannot be assumed sufficient. Resolve it via existing peripheral capabilities or replace one of the five opcodes and remeasure. Do not add a sixth instruction to cover an unverified requirement.

## 4. Resource evidence and a 30% acceptance gate

| Comparison baseline, 16 register addresses | Existing flattened generic cells | Maximum for 30% reduction |
|---|---:|---:|
| Single-cycle, bit instructions enabled | 3,700 | 2,590 |
| Four-cycle multi-cycle, bit instructions enabled | 3,806 | 2,664 |

Source: [checked-in timing comparison](timing-modes.md). In an additional **hierarchy-preserving** Yosys/slang plus ABC run at the same baseline, the single-cycle build reports 3,593 generic cells, including 1,617 in the register file, 1,020 in the ALU, 89 in the branch comparator, 85 in immediate generation and 156 in decode. The four-cycle build reports 3,636 cells under that different mapping scope, with the same child block counts. The module figures locate savings and cannot be subtracted from the flattened totals to predict the result. This study did not synthesize the proposed five-opcode build. Reproduce the hierarchy diagnosis with Yosys/slang using `read_slang --keep-hierarchy --top m_vlsit_mrv_cpu -G PARA_COMPACT_REGS=1 -G PARA_BIT_IMM=1 -G PARA_MULTI_CYCLE=0` followed by the RTL file list, then `synth -top m_vlsit_mrv_cpu -noabc; abc -g simple; stat -hierarchy`. Use the flattened flow in the timing comparison for the acceptance gate.

| Proposed change | Hardware effect to measure |
|---|---|
| Drop the general-purpose register file | Removes 15 × 32 writable payload bits, 15 validity bits and two general read networks in the existing compact profile. Keep PC, one return PC, in-handler and IRQ-pending state. |
| Drop the full RV32 ALU and immediate formats | Retain a bounded PC increment/offset path, one selected-bit read, small decode and fixed bus data formatting. Eliminate unused RV32 stage payload. |
| Narrow address/control storage | Store ROM word indices and MMIO aperture offsets. Construct the fixed high APB address bits at the BIU boundary. Use a 1-bit status match and captured error at completion for POLL instead of a general 32-bit architectural load register. |
| Bound buffering | Baseline demand fetch with at most one response slot. Measure a one-word optional look-ahead separately and retain only if it improves latency within budget. |

Synthesize each proposed configuration at the same boundary and tool settings as the 3,700/3,806-cell baselines. Count the Core, ROM adapter, added BIU logic and any required bridge specific to this design. Report the underlying ROM macro separately, including usable bits, physical organization and area. Record whether aliases and the watchdog already exist or add hardware elsewhere in the SoC. Report generic cell count, sequential bits and mapped area where a library exists. Accept the resource target only after comparing measured results.

## 5. Decisions before RTL

1. Confirm whether BIU ownership with a dedicated ROM lane is sufficient or the ROM must be behind the same external APB4 bus.
2. Supply the power/clock/reset and IRQ register map, including set/clear aliases, legal command widths, acknowledgment behavior and watchdog. Assemble the real boot, shutdown, wake and multi-source ISR paths using the five opcodes and measure occupied ROM words.
3. Select macro organization and supported CPU stage counts. Measure boot/redirect latency, worst poll/IRQ response given the bridge, and one-outstanding request behavior. Keep the existing critical depth targets as comparison gates and evaluate 800 MHz with the selected PVT, macro and APB constraints.
4. After selecting the profile, update the hardware specification's ISA, BIU ownership, fault and reset scenarios. Then implement and verify ordered transactions, APB waits/errors, interrupt return, canceled ROM responses and power sequence behavior.
