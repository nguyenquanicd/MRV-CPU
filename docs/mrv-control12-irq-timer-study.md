# MRV-CPU control profile: vectored interrupts and internal timer

Architecture proposal, 2026-12-13. This proposal supersedes the five-instruction limit in the [earlier fetch and resource study](mrv-control5-biu-study.md). It retains the dedicated ROM lane inside the BIU, APB4 for peripheral data and the specified reset-only halt after a matched APB error. It proposes **10 instructions out of an allowed maximum of 12**, without a general-purpose register file. Neither the area reduction nor the product frequency has been implemented or measured for this profile.

## 1. Proposed build

| Design choice | Starting point | Why it is small |
|---|---|---|
| Instruction format | Fixed 24-bit logical word, 4-bit opcode, one instruction per ROM access | Simple decoder and word PC; no cross-word unpacker |
| Instruction fetch | BIU-local ROM lane with direct response when timing permits | APB remains a data path; no APB SETUP/ACCESS cost per fetched instruction |
| IRQ sources | PARA_IRQ_NUM = 4, candidate supported range 1–8 | A static mask, one pending bit per source and a fixed priority encoder |
| Maximum nested depth | PARA_IRQ_NEST_DEPTH = 2, candidate range 1 through the smaller of IRQ count and 4 | Bounded stack storing only return word PC and previous priority |
| Timer | One 20-bit down-counter, compile-time prescaler, sticky expiry | Same hardware for delay and timeout; no counter per interrupt or software thread |
| MMIO | 256 aligned words in the fixed window with optional platform SET/CLR aliases | Word-index addressing and narrow descriptors; no general address ALU |

The dedicated ROM path and synchronous/asynchronous ROM selection follow the previous study. The CPU continues to run on the always-on clock. Waiting for a timer or interrupt suppresses new instruction fetch and APB traffic and does not stop the clock used by the timer or synchronizers. A physical clock-gating change needs a separate clocking decision.

## 2. Instruction set

| Instruction | Behavior |
|---|---|
| WRI reg, imm12 | One full-word APB write of a zero-extended literal, including writes to documented ACK registers. |
| BIT reg, bit, value | One APB write to the applicable SET or CLR alias when the target provides it. No software read-modify-write. |
| POLL reg, bit, expected, retry | One APB read from a location safe to read repeatedly. Fall through on match or take a short relative branch on mismatch. |
| JMP target | Jump to a ROM word index. |
| IRET | Pop the return word PC and previous priority. Used in the interrupt service routine (ISR). |
| TSTART ticks | Start the one-shot timer with a positive immediate duration, clear the previous expiry flag and restart the prescaler phase. |
| TWAIT | Wait for the active or already expired timer and then advance. While waiting, accept a qualified higher-priority interrupt and resume the wait on return. |
| JTO target | Branch if the timer expiry flag is set. Does not clear the flag. |
| TCANCEL | Stop the timer and clear expiry. |
| WFI | Wait for an eligible interrupt. If an interrupt wakes an already parked WFI, save its successor PC so IRET resumes after WFI. |

Four opcode bits allow sixteen patterns, but only ten are legal in this proposal. Remaining entries are reserved, with fail-stop handling to be frozen in the detailed specification. No assembler macros create additional hardware opcodes. WRI is limited to 12 immediate data bits. High individual bits use BIT where aliases exist. Arbitrary 32-bit immediate writes, dynamic addresses and general computation are outside this profile. If real firmware needs full-width writes, evaluate one optional literal-word write instruction against the 12-opcode budget and compare its two-word cost against peripheral aliases.

Encoding check for the 24-bit proposal: bits [23:20] denote the opcode. An MMIO instruction allocates [19:12] to the word index. WRI uses [11:0] for the literal. POLL uses five bits for the status bit, one for its expected value and six for a signed retry displacement (−32 to +31 words relative to the following PC). BIT uses the corresponding bit/value fields and reserves unused bits. TSTART uses up to 20 immediate bits. Short local branches with JMP trampolines are an assembler concern. A physical 24-bit ROM macro would store 3 bytes per logical word. A 32-bit macro uses one padded word per instruction to keep fetch simple. No production code-size claim is made.

## 3. Nested vectored interrupts

Numbering example: IRQ0 has the highest priority. IRQ source IDs map to static priorities. A higher-priority pending interrupt can preempt at a safe boundary; same or lower priority cannot preempt. Use an elaboration-time static enable mask if a product needs to remove unused sources. The starting point needs neither a programmable priority register file nor a runtime CPU-specific interrupt mask instruction.

1. Synchronize asynchronous sources individually with two flip-flops when required by integration, and record a sampled rising edge in a per-source pending bit. Recommend source-side stretching or assertion long enough to meet the receiver's capture envelope. Multiple events for an already pending source coalesce. If the producer requires lossless event counts it must also maintain status or a count externally.
2. Choose the highest eligible registered pending source. Clear that accepted pending event on entry. A genuinely new sampled edge on the same source and same entry edge can set pending again. This rule applies to a grant selected from old registered pending state and avoids duplicating an edge used for immediate bypass. Return to the platform handler code to acknowledge the real source; clearing CPU pending does not clear the peripheral.
3. Use an aligned vector base and fixed slot stride so the vector word index is formed by concatenation rather than a full-width adder or table RAM. For the starting point, a two-word slot can execute an ACK and IRET directly. The integrator aligns the base to the power-of-two vector window, reserves vector space for each enabled source and uses JMP for longer handlers.
4. Push return word PC and prior priority, then redirect. At a depth limit, hold further eligible sources pending and finish the current handler. Never overwrite a live frame. IRET pops one frame. Enforce an explicit definition for IRET at depth zero during detailed design. For four IRQs and a 10-bit word PC, a design using a 3-bit priority code including the thread level needs two 13-bit stack entries, or **26 payload bits**, plus pointer, pending bits, synchronizers and current level. This is an illustrative storage count, not a cell estimate.
5. Admit interrupt entry between instructions, while parked in TWAIT or WFI, or after a successfully completed APB operation. While a selected APB transfer is in flight, keep IRQ pending and do not abort the transaction. A qualified PSLVERR wins over interrupt entry, leaves PC at the faulting instruction and makes the Core halt until reset. In a TWAIT interruption save the TWAIT PC so its condition is rechecked. In a WFI wake from the parked state save the next PC.

Fixed vector IDs, strict priority and bounded context storage are design choices for this CPU. Higher-priority preemption and a current interrupt level are established precedents, but the proposed profile does not implement Arm NVIC or RISC-V CLIC compliance. [Arm interrupt preemption](https://support.arm.com/documentation/ihi0048/b/Interrupt-Handling-and-Prioritization/Interrupt-prioritization/Preemption) · [RISC-V CLIC draft](https://github.com/pulp-platform/clic/blob/master/doc/clic.adoc)

## 4. One internal timer

The timer is a single clock-domain one-shot: fixed prescaler, down-counter, active state and sticky expired bit. At TSTART commit load N positive ticks and restart the tick phase. After N complete tick intervals set expired, stop decrementing and hold expired until TSTART, TCANCEL or reset. The internal timer is independent of instruction progress and keeps running in TWAIT, WFI, APB waits and nested ISRs. It can wake TWAIT without allocating an extra external IRQ source. WFI is an IRQ-only wait in this draft.

At 800 MHz, PARA_TIMER_DIV=800 gives **1 μs per tick**. A 20-bit value from 1 to 1,048,575 ticks gives **1 μs to 1.048575 s**. At another clock rate or divider, document the actual tick time. The prescaler increment and counter decrement are separate timing paths and should use local enables. Terminal detection and sticky expiry should not feed a long combinational path to APB or the interrupt encoder. Prescaling is a standard timer technique. [OpenTitan timer theory](https://opentitan.org/book/hw/ip/rv_timer/doc/theory_of_operation.html)

**Ownership:** the smallest build reserves the timer for foreground firmware. ISRs may preempt a timed wait, but their firmware must not rearm, cancel or consume the same timer. Use a firmware build check for this restriction and evaluate a cheap depth guard if required. Only if actual ISR code requires independent deadlines, consider one free-running counter plus a deadline/valid slot for each allowed context. Measure its area and response semantics before selecting it. Saving and restoring a raw down-counter value would incorrectly pause an elapsed-time foreground deadline.

**Timeout scope:** JTO can enforce a software deadline on polling once the instruction stream has control. It cannot cancel an APB access that never sees PREADY. To bound a dead peripheral, the always-on bridge should supply a specified bounded error response or the system must supply a separate recovery path. Successful or failed APB completion remains precise and the existing sticky fault policy applies. Verify simultaneous timer expiry, polling success, APB error and IRQ according to the specified boundary priorities.

~~~asm
; Fixed delay, two words.
TSTART 200
TWAIT

; One-shot polling timeout. The deadline is checked before each read.
TSTART 5000
retry:
    JTO      timeout
    POLL     PWR_STATUS, GOOD_BIT, 1, retry
    TCANCEL

; Typical short vectored ISR when the acknowledgement fits imm12.
irq_slot:
    WRI      IRQ_ACK, ACK_MASK
    IRET
~~~

## 5. Resource and sign-off plan

Keep the 30% reduction target versus the existing **16-register** build. The previously measured generic-cell baselines are 3,700 (single-cycle) and 3,806 (four-cycle multi-cycle), giving limits **2,590** and **2,664** respectively. The principal structural savings remain removal of the two-read general-purpose register file, RV32 decode/immediate datapath and general ALU. In place of them count the narrow PC arithmetic, fixed MMIO formatting, two IRQ frames, pending logic, timer/prescaler, dedicated ROM lane and APB BIU. Do not attribute the previous profile's area projection to this build without including these new blocks. [Existing measured comparison](timing-modes.md)

1. Compile representative startup, shutdown, delay, timeout and nested ISR programs into the proposed format. Measure instructions, occupied ROM words including aligned vector slots, approved macro capacity and observed wait/IRQ behavior. Verify dependencies on SET/CLR aliases and literal widths.
2. Synthesize the reference configuration with four IRQ inputs, two nested entries and one timer. Sweep IRQ counts and depth independently to show area and path sensitivity. Compare against the same flattened Yosys/ABC flow, excluding the same external ROM in both builds. Report the physical ROM separately.
3. Verify nested preemption, same/lower-priority deferral, stack-full behavior, simultaneous edge and return, IRQ during TWAIT and APB wait, WFI wake PC, reset during wait and precise APB fault halt. Verify deadline progression through nested handlers under the one-owner policy.
4. Preserve the 800 MHz target and validate the actual ROM/bridge timing. Additional depth bottlenecks are the vector priority selection, interrupt stack mux and timer terminal detection. Measure them before adding cycles or buffering.

Open product inputs: maximum number of IRQ sources and simultaneously nested handlers, minimum timer resolution and maximum delay, whether ISRs need an independent timer, actual MMIO/IRQ acknowledgement maps, and whether ROM may use a dedicated lane within the BIU. These decisions precede the normative spec change and RTL implementation.
