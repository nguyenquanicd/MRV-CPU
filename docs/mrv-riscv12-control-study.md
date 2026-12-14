# MRV-CPU control profile with 12 standard RISC-V instructions

Proposal, 2026-12-13. This replaces the custom encoding and custom instructions in the [earlier control proposal](mrv-control12-irq-timer-study.md). It retains a dedicated ROM lane inside the BIU, configurable interrupt inputs, nested interrupts, one internal timer, and the previously selected APB fault-halt policy as a platform feature pending integration review.

## 1. Meaning of the compatibility claim

Each supported instruction uses its standard 32-bit RISC-V encoding and architectural semantics. This is a **whitelisted subset of 12 instructions**, using the 16-register programming model. It is not a complete RV32E, Zicsr, Zbs or privileged architecture implementation. A complete RV32E base keeps all RV32I base instructions and changes the integer register count, so it cannot fit the 12-instruction maximum. The subset excludes 16-bit compressed encodings and the previous proposed 24-bit instruction word. [RV32E base specification](https://docs.riscv.org/reference/isa/unpriv/rv32e.html) · [RV32I instruction formats](https://docs.riscv.org/reference/isa/unpriv/rv32.html)

If full RISC-V ISA-profile conformance is the product requirement, replace the 12-instruction limit with a firmware usage limit and implement the required ISA in RTL. Until that decision changes, report the narrower compatibility claim.

## 2. Instruction-by-instruction comparison

The current implementation and ROM builder advertise 15 base encodings and four optional bit-immediate encodings. All 19 appear below. The proposed profile retains nine and adds three.

| Instruction | Current | Proposed | Reason or replacement |
|---|---|---|---|
| ADD | Yes | Drop | ADDI covers address increments and the stack pointer. Variable addition is outside this control profile. |
| SUB | Yes | Drop | Internal timer performs countdown in hardware. |
| AND | Yes | Drop | Use BEXTI for one-bit status and peripheral aliases for writes. |
| OR | Yes | Drop | Use the peripheral's write-only SET alias when available. |
| ADDI | Yes | Keep | Constants, stack pointer/descriptors and register moves. |
| ANDI | Yes | Drop | BEXTI covers single-bit status at any bit position. |
| ORI | Yes | Drop | Compose static literals with LUI and ADDI. |
| LUI | Yes | Keep | Peripheral base addresses, literals and interrupt masks. |
| AUIPC | Yes | Drop | Use fixed-linked boot ROM and PC-relative JAL. Position-independent address formation is outside the profile. |
| LW | Yes | Keep | Read peripheral/timer state and restore interrupt context. |
| SW | Yes | Keep | Write peripheral/timer registers and save interrupt context. |
| BEQ | Yes | Keep | Compare/poll and branch on equality. |
| BNE | Yes | Keep | Branch on inequality without an extra jump when polling for zero or comparing full status words. |
| JAL | Yes | Keep | Short calls, fixed-vector stubs and jumps. |
| JALR | Yes | Keep, correct target behavior | Indirect jumps and ordinary subroutine return. |
| BSETI | Optional | Drop | SET alias or write a preformed command value. |
| BCLRI | Optional | Drop | CLR alias or write a preformed command value. |
| BINVI | Optional | Drop | Use a peripheral toggle alias when documented. |
| BEXTI | Optional | Keep | Extract a status bit into bit 0 without constructing a mask. |
| CSRRW | No | Add | Atomic CSR replacement for M-mode setup and context restore. |
| CSRRS | No | Add | Read a CSR with rs1=x0 and set selected bits, including explicit MIE re-enable. |
| MRET | No | Add | Return to mepc and apply the standard machine status update. |

Source encoding: RV32I for the eight retained base instructions, Zbs for BEXTI, Zicsr for CSRRW and CSRRS, and the machine privileged specification for MRET. CSRRW and CSRRS are each one instruction; do not silently include immediate variants. [Zbs instructions](https://docs.riscv.org/reference/isa/unpriv/b-st-ext.html) · [Zicsr semantics](https://docs.riscv.org/reference/isa/unpriv/zicsr.html) · [Machine-level ISA](https://docs.riscv.org/reference/isa/priv/machine.html)

Correction to the baseline: JALR must clear only target **bit 0**. With IALIGN=32, a target with bit 1 still set causes an instruction-address-misaligned exception on the jump itself, with no ordinary link-register write. Apply the alignment rule to other taken control transfers as required. Reject unsupported encodings through the defined illegal-instruction handling rather than relying on a silent PC advance. The baseline behavior described in TOP `9.1 clears two bits and must not carry over into this profile. [Standard jump and alignment rules](https://docs.riscv.org/reference/isa/unpriv/rv32.html)

## 3. Nested and vectored interrupt proposal

- Keep `PARA_IRQ_NUM` and `PARA_IRQ_NEST_DEPTH`. Start with four inputs and a verified two-entry nesting policy. One possible platform mapping is IRQ0–IRQ3 to machine interrupt causes 16–19, with corresponding `mie`/`mip` bits. In vectored mode use the standard `mtvec.BASE + 4 × cause` address. Reserve one standard 32-bit slot per cause; use `jal x0, handler` in a longer handler's slot. Use platform-defined priority for those causes. A platform with only a single machine-external cause instead needs software dispatch after reading the interrupt controller. [Machine-level vectoring and platform causes](https://docs.riscv.org/reference/isa/priv/machine.html)
- On entry save the return PC in `mepc` and update `mcause` and `mstatus` as specified. IRQ entry shall not write x1. Before enabling nested interrupts, firmware saves the CSRs it needs to restore and any clobbered general-purpose registers, sets the higher-priority mask, and re-enables MIE using CSRRS. The handler acknowledges its own source using the peripheral contract. Before return mask admission, restore the saved state, and execute MRET.
- The proposed depth limit is enforced by the verified interrupt dispatcher/firmware policy, or by a platform arbiter that qualifies pending inputs while the configured depth is full. A parameter alone cannot prevent a faulty handler from overwriting its context. Higher pending requests remain pending. Do not make MRET secretly restore a private architectural context stack instead of executing its standard behavior.
- A compact stack must be accessible to LW/SW and available in the always-on domain. Size it after measuring per-handler saves and maximum depth. A small local scratch RAM may reduce APB stalls. Its area, and any external arbitration needed for nesting, belong in the resource accounting. Use the existing architectural fault-halt decision as a platform policy. If standard privileged access-fault trap behavior is also a product requirement, explicitly resolve its interaction with the reset-only hardware halt before freezing compliance claims.

## 4. Timer and short firmware

Use one internal countdown timer with a minimal memory-mapped register interface (load/start, sticky expiry status and cancel/clear, subject to register-map design). All accesses use LW/SW. Delay and timeout become firmware sequences. The timer remains active through interrupt service and APB wait. A blocked APB transfer still needs the platform completion/recovery path. Keep the proposed 20-bit timer and divider 800 as a starting point, giving a 1 us tick at 800 MHz.

This is a platform timer. Do not advertise it as the standard 64-bit `mtime/mtimecmp` facility. If timer expiry must raise an interrupt, give it a documented platform source and priority. [RISC-V machine timer definition](https://docs.riscv.org/reference/isa/priv/machine.html)

Example polling a peripheral bit, with `s0` already holding the register base:

~~~asm
poll:
    lw    t0, STATUS(s0)
    bexti t0, t0, READY_BIT
    beq   t0, x0, poll
~~~

This loop uses three standard instructions or 12 bytes. Runtime constants, handler save/restore and vector placement add words. For shorter firmware, group MMIO behind a common base and 12-bit signed offsets, use hardware SET/CLR aliases, reserve a low-width timer status word that is zero until expiry, and use only the clobbered registers in each ISR prologue. Long wait loops can optionally trade BNE for the standard WFI instruction if power and wake behavior matter more than an occasional extra branch. Under that option there are still 12 supported instructions. WFI and its wake semantics would need an explicit scope and timer interrupt mapping before adoption. Fetch remains through a BIU-local ROM lane, with one 32-bit word per instruction.

## 5. Resource and verification gate

Loss of the custom sequencer's no-register datapath is material. The RISC-V profile keeps 16 architectural register addresses, 32-bit address/integer arithmetic and adds trap CSRs. Do not predict the previous no-register estimate for it. Compare with the existing 16-register flattened baselines of 3,700 and 3,806 cells. The 30% thresholds are **2,590** and **2,664** cells. Optimize by pruning unused arithmetic functions, sharing the arithmetic path where the instruction schedule permits it, reducing register-file mux overhead, and evaluating one read port for compatible multi-cycle profiles. Account for any extra operand-read cycle and count all required timer, IRQ and stack hardware. Maintain the 800 MHz and logic-depth acceptance criteria from the timing specification without claiming closure.

Use the RISC-V toolchain for these encodings and whitelist the emitted machine instructions after linking. Standard compiler configuration flags and an ILP32E ABI alone cannot restrict generated code to these 12 instructions. Reject library calls, pseudo-instruction expansions and unsupported encodings that survive the link. Include tests for exact instruction encodings; JALR with a misaligned target; trap entry and MRET; nested interrupts with competing priorities and a depth limit; delay and timeout; and APB error/reset priority.
