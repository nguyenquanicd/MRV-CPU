# Mini RISC-V CPU Specification

This document describes the historical merged reference. For the three active repository variants, see the [MRV-CPU Overall Specification](MRV-CPU-OVERALL-SPEC.md).

## Overview

This document specifies a small RISC-V CPU with selectable single-cycle and multi-cycle instruction timing, a shared datapath, and one external interrupt input.

## Architecture

- **ISA**: RISC-V RV32I subset
- **Data Width**: 32-bit
- **Address Width**: 32-bit
- **Registers**: 32 general-purpose register addresses by default (x0–x31), with x0 hardwired to zero. The compact profile exposes x0–x15.
- **Memory**: Harvard architecture (separate Instruction and Data memory)
- **Endianness**: Little-endian
- **Clock**: Single system clock
- **Reset**: Active-low synchronous reset

![Single-cycle datapath reference](images/architecture.png)

---

## Hardware Components

### Top-level interface

| Signal | Direction | Width | Contract |
|---|---|---:|---|
| `i_clk` | In | 1 | CPU and APB clock |
| `i_rst_n` | In | 1 | Active-low synchronous reset |
| `i_interrupt` | In | 1 | Active-high interrupt input, synchronized internally |
| `o_imem_addr` | Out | 32 | Byte address of the current instruction |
| `i_imem_data` | In | 32 | Combinational instruction response to `o_imem_addr` |
| `o_paddr`, `o_pwdata` | Out | 32 each | APB byte address and write data |
| `o_pwrite`, `o_psel`, `o_penable` | Out | 1 each | APB command and phase |
| `i_prdata` | In | 32 | APB read data for completed reads |
| `i_pready` | In | 1 | APB completion in ACCESS |

| Parameter | Width | Default | Contract |
|---|---:|---|---|
| `PARA_RESET_VECTOR` | 32 | `0x1000` | Word-aligned boot entry |
| `PARA_INT_VECTOR` | 12 | `0x100` | Word-aligned interrupt entry, zero-extended |
| `PARA_BIT_IMM` | 1 | 1 | Enable the four immediate single-bit instructions |
| `PARA_COMPACT_REGS` | 1 | 0 | Implement x0–x15 only when set |
| `PARA_MULTI_CYCLE` | 1 | 0 | 0 selects single-cycle timing. 1 selects multi-cycle timing, with one instruction in flight. |

### Instruction timing modes

| Instruction | Single-cycle | Multi-cycle |
|---|---:|---:|
| ALU, branch, jump, and upper immediate | 1 cycle | 4 cycles |
| APB load or store with zero wait states | 4 cycles | 7 cycles |

Each APB wait state adds one cycle in either mode. Multi-cycle captures the ROM word in **Fetch**, captures operands and controls in **Decode**, captures the ALU result in **Execute**, and updates PC and register state in **Complete**. Complete waits for APB when required. In multi-cycle mode, an interrupt can enter at Fetch. Any interrupt received while an instruction is in flight remains pending until the next boundary.

`PARA_MULTI_CYCLE` is an elaboration-time parameter. Both modes instantiate one register file, decoder, immediate generator, ALU, comparator, and BIU. This lets the same ROM image run in either mode. Software and peripherals that use cycle-based timing must account for the different instruction latency.

See the [measured critical path comparison](timing-modes.md) for both register profiles.


### IMEM (Instruction Memory - ROM) (external)
| Port | Width | Direction | Description |
|------|-------|-----------|-------------|
| addr | 32-bit | Input | Instruction address |
| instr | 32-bit | Output | Instruction data (combinational read) |

### BIU (Bus Interface Unit)

The BIU implements the APB3 master interface for data memory and peripheral access.

![BIU Logic Diagram](images/biu_logic.png)

**Note:** Flip-flops are added to output signals (PADDR, PWDATA, PWRITE) and input data (PRDATA) to relax timing.

#### Inputs/Outputs

| Port | Width | Direction | Description |
|------|-------|-----------|-------------|
| addr | 32-bit | Input | Data address from CPU |
| dataW | 32-bit | Input | Data to write from CPU |
| dataR | 32-bit | Output | Data read to CPU |
| MemR | 1-bit | Input | Read enable (active high) |
| MemW | 1-bit | Input | Write enable (active high) |

**APB3 Interface (BIU → External Bus)**

| Port | Width | Direction | Description |
|------|-------|-----------|-------------|
| PADDR | 32-bit | Output | Address to APB3 bus |
| PWDATA | 32-bit | Output | Write data to APB3 bus |
| PRDATA | 32-bit | Input | Read data from APB3 bus |
| PWRITE | 1-bit | Output | Write=1/Read=0 control |
| PSEL | 1-bit | Output | Slave select |
| PENABLE | 1-bit | Output | Transfer strobe |
| PREADY | 1-bit | Input | Slave ready (0=wait, 1=complete) |

**Stall Signal (BIU → CPU)**

| Port | Width | Direction | Description |
|------|-------|-----------|-------------|
| BIU_stall | 1-bit | Output | Stall request (1=busy, 0=ready) |

#### BIU State Machine

| State | PSEL | PENABLE | Next State |
|-------|------|---------|------------|
| IDLE | 0 | 0 | SETUP (if MemR/MemW) |
| SETUP | 1 | 0 | ACCESS |
| ACCESS | 1 | 1 | ACCESS (if !PREADY) / DONE (if PREADY) |
| DONE | 0 | 0 | IDLE |

![BIU State Machine Diagram](images/biu_state_machine.png)

**State transitions:**

- **IDLE → SETUP**: When `memR || memW` (memory access requested)
- **SETUP → ACCESS**: Unconditional (1 cycle)
- **ACCESS → DONE**: When `PREADY` (transfer complete)
- **ACCESS → ACCESS**: When `!PREADY` (wait states inserted)
- **DONE → IDLE**: Unconditional (1 cycle)

**Transaction cycles:**

- **MemR cycle**: IDLE → SETUP → ACCESS → [ACCESS...] → DONE → IDLE (capture PRDATA when PREADY=1)
- **MemW cycle**: IDLE → SETUP → ACCESS → [ACCESS...] → DONE → IDLE (write complete when PREADY=1)

#### BIU Waveforms

**BIU Read Cycle (Read)**

![BIU Read Waveform](images/biu_read.png)

**BIU Write Cycle (Write)**

![BIU Write Waveform](images/biu_write.png)

#### Stall Logic

The BIU asserts `BIU_stall=1` while an APB request must wait. The top-level completion logic holds the PC and suppresses register writeback until the stall clears.

**Effects while BIU_stall is asserted:**

| Signal | Value | Effect |
|--------|-------|--------|
| PC update | Disabled | Hold the current instruction address |
| Register-file write | Disabled | Delay writeback until instruction completion |
| All other signals | Unchanged | Hold constant |

### Registers

#### PC (Program Counter)
- 32-bit register holding current instruction address
- Updates on each clock cycle (gated by `BIU_stall`)

#### RegFile (Register File)

![Register File Diagram](images/register_file.png)

- 32 x 32-bit registers
- Two read ports (rsR1, rsR2)
- One write port (rsW, dataW, RegWEn)
- x0 always reads as 0. Reset clears per-register validity bits. Each other register reads as zero until its first write after reset.

### ALU (Arithmetic Logic Unit)

![ALU Diagram](images/alu.png)

| Input | Width | Description |
|-------|-------|-------------|
| dataA | 32-bit | First operand |
| dataB | 32-bit | Second operand |
| ALUSel | 4-bit | Operation select |

| Output | Width | Description |
|--------|-------|-------------|
| dataC | 32-bit | Result |

| ALUSel | R-type | I-type |
|--------|--------|--------|
| 0000 | ADD: rd = rs1 + rs2 | ADDI: rd = rs1 + imm |
| 1000 | SUB: rd = rs1 - rs2 | N/A |
| 0110 | OR: rd = rs1 \| rs2 | ORI: rd = rs1 \| imm |
| 0111 | AND: rd = rs1 & rs2 | ANDI: rd = rs1 & imm |
| 1001 | B: rd = rs2 | N/A |
| other | **reserved** | **reserved** |

### ImmGen (Immediate Generator)

![ImmGen Diagram](images/immgen.png)

| Input | Width | Description |
|-------|-------|-------------|
| instr | 32-bit | Instruction bits [31:7] |
| ImmSel | 5-bit | Immediate type select |

| Output | Width | Description |
|--------|-------|-------------|
| imm | 32-bit | Sign-extended immediate |

| ImmSel | Type | Instructions |
|--------|------|--------------|
| 00001 | I | addi, andi, ori, jalr, lw |
| 00010 | S | sw |
| 00100 | B | beq |
| 01000 | U | lui |
| 10000 | J | jal |

### BranchComp (Branch Comparator)

![BranchComp Diagram](images/branchcomp.png)

| Input | Width | Description |
|-------|-------|-------------|
| dataR1 | 32-bit | First register value |
| dataR2 | 32-bit | Second register value |

| Output | Width | Description |
|--------|-------|-------------|
| BrEq | 1-bit | 1 if dataR1 == dataR2 |

### Interrupt Logic

- The active-high external interrupt passes through two synchronizer stages and a rising edge detector.
- At an instruction boundary, an interrupt takes priority over the next instruction. The CPU saves its address in `x1` and loads `PC` with the zero-extended `INT_VECTOR` (default `0x100`).
- If an APB transfer has already started, the CPU records the interrupt in a single pending bit. The memory instruction completes before interrupt entry, so `x1` receives the address of the following instruction. Multiple edges while the pending slot is occupied coalesce into one request.
- Synchronous reset takes priority over interrupt entry. It clears the pending bit and loads `PC` with `RESET_VECTOR` (default `0x1000`).

Interrupt entry selects the vector and the `x1` write directly in the top module. It also prevents the displaced instruction from starting an APB transfer.

---

## Control Signals

| Signal | Width | Description |
|--------|-------|-------------|
| PCSel | 2-bit | PC source (00=PC+4, 01=jump/branch, 1x=hold PC) |
| RegWEn | 1-bit | Register write enable |
| ImmSel | 5-bit | Immediate type selector |
| ASel | 1-bit | ALU input A source (0=rs1, 1=PC) |
| BSel | 1-bit | ALU input B source (0=dataR2, 1=imm) |
| ALUSel | 4-bit | ALU operation select |
| MemR | 1-bit | Memory read enable (active high) |
| MemW | 1-bit | Memory write enable (active high) |
| WBSel | 2-bit | Writeback source select |

### WBSel Encoding

| WBSel | Source |
|-------|--------|
| 00 | BIU dataR (load) |
| 01 | ALU result |
| 10 | PC + 4 (jal/jalr) |
| 11 | Reserved |

---

## Supported Instructions

**Instruction set**: 15 base RV32I instructions, plus four optional immediate instructions from Zbs.

| Mnemonic | Format | Description |
|----------|--------|-------------|
| `add rd, rs1, rs2` | R | rd = rs1 + rs2 |
| `sub rd, rs1, rs2` | R | rd = rs1 - rs2 |
| `and rd, rs1, rs2` | R | rd = rs1 & rs2 |
| `or rd, rs1, rs2` | R | rd = rs1 \| rs2 |
| `addi rd, rs1, imm` | I | rd = rs1 + imm |
| `andi rd, rs1, imm` | I | rd = rs1 & imm |
| `ori rd, rs1, imm` | I | rd = rs1 \| imm |
| `lw rd, rs1, imm` | I | rd = Memory[rs1 + imm] |
| `sw rs2, rs1, imm` | S | Memory[rs1 + imm] = rs2 |
| `jal rd, imm` | J | rd = PC+4; PC = PC + imm |
| `jalr rd, rs1, imm` | I | rd = PC+4; PC = (rs1 + imm) & ~3 |
| `beq rs1, rs2, imm` | B | if (rs1 == rs2) PC = PC + imm |
| `lui rd, imm` | U | rd = imm << 12 |
| `auipc rd, imm` | U | rd = PC + (imm << 12) |
| `bne rs1, rs2, imm` | B | if (rs1 != rs2) PC = PC + imm |

### Immediate bit operations

With `PARA_BIT_IMM=1`, `bseti`, `bclri`, and `binvi` set, clear, or toggle one bit of `rs1` and write the result to `rd`. `bexti` extracts the selected bit into bit zero and clears the other result bits. Each bit index is an immediate from 0 to 31. These are the [RISC-V Zbs immediate encodings](https://docs.riscv.org/reference/isa/unpriv/b-st-ext.html).

The instructions operate on registers. Firmware can use them between an APB read and write only when the peripheral supports read-modify-write. Use peripheral set/clear aliases or its documented write protocol for shared or side-effecting registers.

Build an assembly ROM with `python utils/build_imem.py path/to/sequence.S --march rv32i_zbs --out-hex sequence.hex --work-dir build/sequence`. The whitelist accepts the immediate forms and rejects variable-index Zbs instructions. For freestanding C, `--optimize s` requests size optimization while keeping the same whitelist.

A one-off set of bit 19 is **4 bytes** with `bseti t0,t0,19`, versus **8 bytes** for `lui t1,0x80` followed by `or t0,t0,t1`. Both forms still need the peripheral read and write if the register has no set alias. Actual ROM savings depend on mask reuse and the production sequence.

For a smaller register file, set `PARA_COMPACT_REGS=1` and build firmware with `--march rv32e_zbs --mabi ilp32e` when the bit instructions are enabled, or `--march rv32e --mabi ilp32e` when they are disabled. The resulting core supports the instructions listed here using the reduced register set. With this profile, an instruction that names x16–x31 as a register operand advances the PC without a register write, branch, or bus access.

### Clock, reset, and power integration

Run the CPU, instruction ROM, and APB completion path from the always-on domain when they are responsible for restoring the switched domains. A local power or clock controller should sequence isolation, reset release, and acknowledgement in the affected domain. Complete APB transactions through an always-on register or bridge even when the target is unavailable. An APB request with no completion holds the CPU and defers interrupt entry indefinitely.

The single-cycle timing budget includes ROM access, decode, register reads, and execute through register writeback or the next PC. The multi-cycle budget checks each stage separately, including the ROM access during Fetch. Establish frequency with the actual ROM macro, target library, and interface delays. The reset validity scheme reduces directly reset register-file bits from 992 to 31 in the full profile while preserving zero reads after reset. The compact profile has 480 data bits and 15 validity bits.


**Notes:**

- Illegal instructions: Undefined behavior (no trap handler)
- Load/store addresses must be word-aligned (`addr[1:0] = 00`)
- Unaligned memory accesses: Undefined behavior

## Instruction Encodings

### R-Format (add, sub, and, or)
```
31        25 24    20 19    15 14    12 11         7 6       0
+------------+---------+---------+---------+-----------+-------+
|  funct7    |  rs2    |  rs1    | funct3  |    rd     | opcode|
+------------+---------+---------+---------+-----------+-------+
```

| Instruction | inst[30] | inst[14:12] | inst[6:2] | opcode |
|-------------|----------|-------------|-----------|--------|
| add | 0 | 000 | 01100 | 0110011 |
| sub | 1 | 000 | 01100 | 0110011 |
| and | 0 | 111 | 01100 | 0110011 |
| or | 0 | 110 | 01100 | 0110011 |

![R-Format Instruction Datapath](images/r_format.png)

### I-Format (addi, andi, ori, jalr, lw)
```
31        20 19    15 14    12 11         7 6       0
+------------+---------+---------+-----------+-------+
| imm[11:0]  |  rs1    | funct3  |    rd     | opcode|
+------------+---------+---------+-----------+-------+
```

| Instruction | inst[14:12] | inst[6:2] | opcode |
|-------------|-------------|-----------|--------|
| addi | 000 | 00100 | 0010011 |
| andi | 111 | 00100 | 0010011 |
| ori | 110 | 00100 | 0010011 |
| jalr | 000 | 11001 | 1100111 |
| lw | 010 | 00000 | 0000011 |

![I-Format Instruction Datapath](images/i_format.png)

![Load Word (lw) Datapath](images/lw_datapath.png)

![Jump and Link Register (jalr) Datapath](images/jalr_datapath.png)

### S-Format (sw)
```
31        25 24    20 19    15 14    12 11         7 6       0
+------------+---------+---------+---------+-----------+-------+
| imm[11:5]  |  rs2    |  rs1    | funct3  | imm[4:0]  | opcode|
+------------+---------+---------+---------+-----------+-------+
```

| Instruction | inst[14:12] | inst[6:2] | opcode |
|-------------|-------------|-----------|--------|
| sw | 010 | 01000 | 0100011 |

![Store Word (sw) Datapath](images/sw_datapath.png)

### J-Format (jal)
```
31        20 19    12 11         7 6       0
+------------+-----------+-----------+-------+
|imm[20|10:1] | imm[11] | imm[19:12]| opcode|
+------------+-----------+-----------+-------+
```

| Instruction | inst[6:2] | opcode |
|-------------|-----------|--------|
| jal | 11011 | 1101111 |

![Jump and Link (jal) Datapath](images/jal_datapath.png)

### B-Format (beq)
```
31        25 24    20 19    15 14    12 11         7 6       0
+------------+---------+---------+---------+-----------+-------+
|imm[12|10:5]|  rs2    |  rs1    | funct3  |imm[4:1|11]| opcode|
+------------+---------+---------+---------+-----------+-------+
```

| Instruction | inst[14:12] | inst[6:2] | opcode |
|-------------|-------------|-----------|--------|
| beq | 000 | 11000 | 1100011 |

![Branch Equal (beq) Datapath](images/b_format.png)

### U-Format (lui)
```
31        12 11         7 6       0
+------------+-----------+-------+
| imm[31:12] |    rd     | opcode|
+------------+-----------+-------+
```

| Instruction | inst[6:2] | opcode |
|-------------|-----------|--------|
| lui | 01101 | 0110111 |

![Load Upper Immediate (lui) Datapath](images/u_format.png)

---

## Control Signal Table

| Instruction | opcode | inst[6:2] | inst[14:12] | inst[30] | BrEq | PCSel | ImmSel | ASel | BSel | ALUSel | MemR | MemW | RegWEn | WBSel |
|-------------|--------|-----------|-------------|----------|------|-------|--------|------|------|--------|------|------|--------|-------|
| add | 0110011 | 01100 | 000 | 0 | 0 | 00 | - | 0 | 0 | 0000 | 0 | 0 | 1 | 01 |
| sub | 0110011 | 01100 | 000 | 1 | 0 | 00 | - | 0 | 0 | 1000 | 0 | 0 | 1 | 01 |
| and | 0110011 | 01100 | 111 | 0 | 0 | 00 | - | 0 | 0 | 0111 | 0 | 0 | 1 | 01 |
| or | 0110011 | 01100 | 110 | 0 | 0 | 00 | - | 0 | 0 | 0110 | 0 | 0 | 1 | 01 |
| addi | 0010011 | 00100 | 000 | 0 | 0 | 00 | 00001 | 0 | 1 | 0000 | 0 | 0 | 1 | 01 |
| andi | 0010011 | 00100 | 111 | 0 | 0 | 00 | 00001 | 0 | 1 | 0111 | 0 | 0 | 1 | 01 |
| ori | 0010011 | 00100 | 110 | 0 | 0 | 00 | 00001 | 0 | 1 | 0110 | 0 | 0 | 1 | 01 |
| lw | 0000011 | 00000 | 010 | 0 | 0 | 00 | 00001 | 0 | 1 | 0000 | 1 | 0 | 1 | 00 |
| sw | 0100011 | 01000 | 010 | 0 | 0 | 00 | 00010 | 0 | 1 | 0000 | 0 | 1 | 0 | - |
| jal | 1101111 | 11011 | - | - | - | 01 | 10000 | 1 | 1 | 0000 | 0 | 0 | 1 | 10 |
| jalr | 1100111 | 11001 | 000 | - | - | 01 | 00001 | 0 | 1 | 0000 | 0 | 0 | 1 | 10 |
| beq | 1100011 | 11000 | 000 | - | BrEq | 00/01 | 00100 | 1 | 1 | 0000 | 0 | 0 | 0 | - |
| bne | 1100011 | 11000 | 001 | - | !BrEq | 00/01 | 00100 | 1 | 1 | 0000 | 0 | 0 | 0 | - |
| lui | 0110111 | 01101 | - | - | - | 00 | 01000 | 0 | 1 | 1001 | 0 | 0 | 1 | 01 |
| auipc | 0010111 | 00101 | - | - | - | 00 | 01000 | 1 | 1 | 0000 | 0 | 0 | 1 | 01 |
| bseti | 0010011 | 00100 | 001 | 0 | - | 00 | 00001 | 0 | 1 | 0010 | 0 | 0 | 1 | 01 |
| bclri | 0010011 | 00100 | 001 | 1 | - | 00 | 00001 | 0 | 1 | 0011 | 0 | 0 | 1 | 01 |
| binvi | 0010011 | 00100 | 001 | 1 | - | 00 | 00001 | 0 | 1 | 0100 | 0 | 0 | 1 | 01 |
| bexti | 0010011 | 00100 | 101 | 1 | - | 00 | 00001 | 0 | 1 | 0101 | 0 | 0 | 1 | 01 |
| stall | - | - | - | - | - | 1x | - | - | - | - | - | - | 0 | - |

---
