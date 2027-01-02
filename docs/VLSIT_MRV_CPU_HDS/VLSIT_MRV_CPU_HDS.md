---
document_type: asic_ip_design_specification
document_id: "MRV-CPU-HDS"
title: "MRV-CPU Hardware Design Specification"
ip_name: "MRV-CPU"
version: "0.9"
status: "Review Draft"
language: "SystemVerilog IEEE 1800-2017"
rtl_rules: "VLSIT_RTL_Design_Rule.md v2"
csr_spec: "MRV_CPU_CSR.xlsx (draft local control map)"
---

# MRV-CPU Hardware Design Specification

Review draft dated 2026-12-13. Commit `19ceee0` is the implemented baseline. Section 20 records outstanding decisions for the proposed design.

## 1. Purpose, scope, and product context

### 1.1 Purpose and scope

MRV-CPU is a central processing unit (CPU) for an always-on clock, reset and power sequencer in a System on Chip (SoC). One datapath implements 16 selected standard RISC-V instructions, static execution schedules, two instruction Read-Only Memory (ROM) profiles accessed directly from the Core or through a dedicated Bus Interface Unit (BIU) instruction lane, and an Advanced Peripheral Bus (APB4) data Requester. The Core supports vectored nested machine interrupts and one local one-shot timer. The platform owns rail, isolation, clock and reset interlocks, its register map and external fault containment.

### 1.2 Deployment assumptions

Use one functional clock, `i_clk`, with a target of 800 MHz. The production process, voltage, temperature and ROM are pending. Keep the CPU, its boot ROM and the APB completion path in the always-on domain. After power-on reset (POR), the Core starts at `PARA_RESET_VECTOR` in the on-chip ROM. All instruction fetches, including interrupt handlers, use the on-chip ROM through the elaboration-selected path.

### 1.3 Feature summary

| Feature ID | Feature | Required / optional | Configuration condition | Requirements |
|---|---|---|---|---|
| FEAT-001 | Selectable instruction timing | Required | All builds | REQ-PARAM-001, REQ-FUNC-001, REQ-PERF-001 |
| FEAT-002 | Direct or BIU fetch with two ROM profiles | Required | Select fetch routing and ROM timing independently at elaboration | REQ-ROM-001, REQ-ROM-002, REQ-FETCH-001 |
| FEAT-003 | APB4 word transfers | Required | All builds | REQ-APB-001, REQ-APB-002 |
| FEAT-004 | Configurable vectored nesting and synchronous reset | Required | All builds | REQ-INT-001, REQ-INT-002, REQ-RESET-001 |
| FEAT-005 | Sixteen standard RISC-V instruction encodings | Required | Control profile | REQ-ISA-001 |
| FEAT-006 | Internal one-shot timer | Required | All builds | REQ-TMR-001 |

### 1.4 Real-world applications of the features

| Feature ID | Real-world application | Measurable need | Typical values | Consequence | Requirements | Source |
|---|---|---|---|---|---|---|
| FEAT-001 | SoC clock/reset/power sequencer | Select shortest usable schedule | 800 MHz target, 1–4 base cycles | Missed timing or slower sequencing | REQ-PERF-001 | User, 2026-12-13 |
| FEAT-002 | Boot and wake firmware ROM | Same program with either memory interface | 32-bit words, one pending fetch | Wrong instruction can disrupt sequencing | REQ-ROM-001, REQ-ROM-002 | User, 2026-12-13 |
| FEAT-003 | APB clock and power controller | Complete exactly one command per instruction | 32-bit aligned words, one outstanding | Duplicate command or stalled sequence | REQ-APB-001 | User and baseline |
| FEAT-004 | Wake interrupt from the always-on SoC power controller | Preempt a lower-priority handler at a safe boundary | 4 input sources and 2 handler levels in the reference build | Incorrect nesting can overwrite the interrupted context | REQ-INT-001, REQ-INT-002 | User and design proposal |
| FEAT-005 | ROM firmware for the SoC always-on power sequencer | Keep standard machine instructions and a small decoder | 16 instructions, 16 register addresses | An incompatible image can fail at boot | REQ-ISA-001 | User, 2026-12-13 |
| FEAT-006 | SoC power-good, clock lock and reset sequencing | Provide a single internal delay and polling deadline source | 1 us nominal tick at 800 MHz, one configurable 1–32-bit count | Firmware cannot bound a polling loop in the absence of an expiry indication | REQ-TMR-001 | User and design proposal |

## 2. Normative references and precedence

### 2.1 Normative references

| Ref ID | Document and revision | Clauses | Authority |
|---|---|---|---|
| REF-001 | Arm IHI 0024 Issue D, skill `reference/md_doc/vlsit_apb_amba_apb_ihi0024d.md` | ``2.1, 3.1–3.5, 4.1 and Appendix C Issue C | APB4 (Issue C) signaling profile |
| REF-002 | [CPU baseline](../MRV-CPU-SPEC.md) and [timing baseline](../timing-modes.md), `19ceee0` | ISA, interface and implementation results | Existing project behavior |
| REF-003 | VLSIT RTL Design Rules v2, `C:/Users/PC/.agents/skills/vlsit-asic-ip-microspec/reference/templates/VLSIT_RTL_Design_Rule.md` | `2 naming and applicable coding rules | Naming rule: VLSIT v2 for new identifiers. User confirmed the legacy public names i_clk, i_rst_n and i_interrupt as the project interface compatibility rule. |
| REF-004 | IEEE 1800-2017 SystemVerilog | Synthesizable subset | Language |
| REF-005 | User decisions, 2026-12-13 | Static cycle schedules, BIU fetch, APB4, two ROM profiles, 16 standard instructions, nested IRQ, timer, 800 MHz and 30% cell reduction | Product scope |
| REF-006 | [RISC-V RV32I](https://docs.riscv.org/reference/isa/unpriv/rv32.html), [RV32E](https://docs.riscv.org/reference/isa/unpriv/rv32e.html), [Zbs](https://docs.riscv.org/reference/isa/unpriv/b-st-ext.html), [Zicsr](https://docs.riscv.org/reference/isa/unpriv/zicsr.html) and [Machine ISA](https://docs.riscv.org/reference/isa/priv/machine.html) | Encodings, instruction semantics, machine traps and wait behavior | Authority for implemented RISC-V operations |

### 2.2 Source-of-truth and conflict handling

REF-001 defines protocol behavior. REF-005 governs the requested changes. REF-002 governs unchanged behavior. Section 20 records unresolved integration and implementation decisions.

### 2.3 Compliance declaration

This profile defines a 32-bit APB4 Requester with full-word transfers and no APB5 extensions. Apply REF-001 §§3.2, 3.4 and 3.5 to the strobe, error and protection interfaces. An accepted APB error causes the reset-only Core halt defined in DEC-002.

## 3. Requirements and traceability

| ID | Requirement using shall/should/may | Source | Applies to | Verification method |
|---|---|---|---|---|
| REQ-PARAM-001 | Multi-cycle shall accept 2, 3 and 4, default to 4, and reject other active counts at elaboration. Both fetch routes shall reject single-cycle with a synchronous ROM macro at elaboration. | REF-005, DEC-001 | All | TEST-ELAB-01 |
| REQ-FUNC-001 | The core shall retire a successful instruction once and preserve ordered architectural and APB effects across profiles. | REF-002/005 | All | TEST-EQ-01 |
| REQ-ROM-001 | Every instruction fetch shall be sourced exclusively from on-chip ROM. Both routes and ROM timing profiles shall return the same mapped instruction word for a given image and address. | DEC-012, DEC-013 | All | TEST-ROM-01 |
| REQ-ROM-002 | A synchronous request shall have at most one pending response. Reset and redirection shall invalidate stale response associations. | REF-005 | ROM macro | TEST-ROM-02 |
| REQ-FETCH-001 | `PARA_FETCH_VIA_BIU` shall select exactly one instruction path at elaboration. Both paths shall deliver a qualified response at the first available capture edge and operate independently of external APB4. | DEC-013 | All | TEST-ROM-01, TEST-ROM-02 |
| REQ-TMR-001 | The local timer shall count prescaled ticks while the Core waits, latch one-shot expiry, clear it on reload, cancel or reset, and optionally present a local IRQ. | REF-005 | All | TEST-TMR-01 |
| REQ-APB-001 | Each memory instruction shall initiate at most one APB command, held stable through completion. | REF-001 §§3.1, 3.3, 4.1 | All | TEST-APB-01 |
| REQ-APB-002 | A full-word write shall assert four strobes and a read shall assert none. Protection bits shall remain stable through completion. | REF-001 §§3.2, 3.5 | All | TEST-APB-02 |
| REQ-APB-003 | The BIU shall sample PSLVERR only on a selected ACCESS edge with PREADY high and shall deliver the matching error once. An error shall suppress normal load writeback. | REF-001 §3.4, DEC-002 | All profiles | TEST-APB-03 |
| REQ-FAULT-001 | When the Core consumes a matching BIU error, it shall preserve the faulting instruction PC, suppress normal retirement, assert o_fault, and inhibit instruction admission, APB requests and interrupt entry until synchronous reset. | DEC-002 | All profiles | TEST-APB-03, TEST-RST-01 |
| REQ-INT-001 | The Core shall synchronize and retain each external IRQ source independently. An admitted IRQ shall use the machine trap CSR and vector semantics in Section 6.4. | REF-005/006 | All | TEST-IRQ-01 |
| REQ-INT-002 | Higher-priority local IRQs shall be eligible for nested admission only after software saves context and re-enables MIE. The configured window shall defer equal/lower priority and further levels at the configured depth limit. | REF-005/006 | All | TEST-IRQ-02 |
| REQ-RESET-001 | The core shall, on a rising edge with reset asserted, suppress retirement and invalidate pending instruction state. | REF-002 | All | TEST-RST-01 |
| REQ-ISA-001 | The control profile shall implement exactly the 16 standard encodings and semantics in Section 9.1, 16 architectural register addresses including x0, and a defined illegal-instruction trap for unsupported operations. | REF-005/006 | All | TEST-ISA-01 |
| REQ-PERF-001 | The qualified profiles shall meet the generic depth targets in Section 13. | REF-005 | All release profiles | TEST-SYN-01 |
| REQ-PERF-002 | The production profile shall meet 800 MHz at the signed-off library and interface corners. | REF-005 | Production build | TEST-STA-01 |
| REQ-PERF-003 | The production control profile shall use at least 30 percent fewer generic cells than the matching compact baseline, counting the BIU, ROM adapter, IRQ and timer logic. | REF-005 | Production build | TEST-SYN-01 |
| REQ-VER-001 | Verification shall check exact cycle counts and ordered transaction equivalence for legal profiles. | REF-005 | All | TEST-LAT-01, TEST-EQ-01 |

## 4. Features and configurations

| Configuration | Schedule parameters | Base cycles | Stage partition | BIU + combinational | Direct + combinational | BIU + macro | Direct + macro |
|---|---|---:|---|---|---|---|---|
| CFG-S1 | `PARA_MULTI_CYCLE=0` | 1 | Fetch + Decode + Execute + Commit when instruction is available | Legal | Legal | Illegal | Illegal |
| CFG-M2 | `PARA_MULTI_CYCLE=1, PARA_MULTI_CYCLES=2` | 2 | Fetch + Decode → Execute + Commit | Legal | Legal | Legal | Legal |
| CFG-M3 | `PARA_MULTI_CYCLE=1, PARA_MULTI_CYCLES=3` | 3 | Fetch → Decode → Execute + Commit | Legal | Legal | Legal | Legal |
| CFG-M4 | `PARA_MULTI_CYCLE=1, PARA_MULTI_CYCLES=4` | 4 | Fetch → Decode → Execute → Commit | Legal | Legal | Legal | Legal |

BIU and Direct correspond to `PARA_FETCH_VIA_BIU=1` and `0`. Combinational and macro correspond to `PARA_ROM_SYNC=0` and `1`. Per DEC-001, elaboration shall reject `PARA_MULTI_CYCLE=0` with `PARA_ROM_SYNC=1` for either fetch route. The register profile and immediate bit instruction enable are independent.

Base cycles apply to non-memory instructions with combinational ROM. A demand fetch from synchronous ROM adds one cycle, giving 3, 4 or 5 cycles to retirement in CFG-M2, CFG-M3 and CFG-M4 respectively under the conditions in §13.4. Interrupts and APB waits can change end-to-end timing.

## 5. Architecture

### 5.1 Overview and block responsibilities

The structural wrapper exposes one CPU. The Core owns the program counter, selected schedule, decoder, register file, ALU, machine trap state and IRQ admission. The top elaborates one instance of the instruction adapter. With `PARA_FETCH_VIA_BIU=1` it is inside the BIU instruction lane. With `PARA_FETCH_VIA_BIU=0` it connects the Core directly to the on-chip ROM through the top-level wrapper. The BIU owns external APB4 and the local timer and IRQ-window decode in both builds. A fetch never traverses APB4 SETUP/ACCESS. Local control accesses do not assert external PSEL. The internal timer continues on CLK-CORE during WFI, ISR execution and APB waits.

### 5.2 Block diagram

![One Core with BIU ROM and APB4 data paths](figures/mrv_cpu.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "mrv_cpu.drawio",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 80,
    "block_h": 80
  },
  "top": {
    "frame_label": [
      "MRV-CPU",
      "(m_vlsit_mrv_cpu)"
    ],
    "block_label": [
      "MRV-CPU",
      "(m_vlsit_mrv_cpu)"
    ],
    "block_row": [
      "MRV-CPU",
      "Structural top with a statically selected execution schedule.",
      "Section 5.1 and 14.2"
    ]
  },
  "frame_row": [
    "MRV-CPU frame",
    "One CPU with instruction and peripheral interfaces.",
    "Section 5.1 and 14.2"
  ],
  "blocks": [
    {
      "key": "C",
      "label": [
        "u_core",
        "(m_vlsit_mrv_cpu_core)"
      ],
      "width": 320,
      "row": 0,
      "col": 0,
      "row_name": "u_core",
      "function": "One RV32 control datapath with decode, commit, machine trap CSRs and a nested interrupt admission window.",
      "source": "Sections 5, 10 and 14.2"
    },
    {
      "key": "B",
      "label": [
        "u_biu",
        "(m_vlsit_mrv_cpu_biu)"
      ],
      "width": 280,
      "row": 0,
      "col": 1,
      "row_name": "u_biu",
      "function": "Dedicated ROM fetch submodule, local timer and MMIO decode, and separate external APB4 data path.",
      "source": "Sections 6 and 10"
    }
  ],
  "connectors": [
    {
      "id": "CBIU",
      "src": "C",
      "src_side": "R",
      "dst": "B",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "ROM",
      "block": "B",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "ROM",
        "req / word"
      ]
    },
    {
      "id": "IRQ",
      "block": "C",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "IRQ",
        "i_interrupt"
      ]
    },
    {
      "id": "APB",
      "block": "B",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "APB",
        "cmd/rsp"
      ]
    },
    {
      "id": "FLT",
      "block": "C",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "FLT",
        "o_fault"
      ]
    }
  ],
  "interfaces": [
    {
      "id": "ROM",
      "name": "Instruction ROM",
      "category": "custom",
      "active": "SoC ROM <-> u_biu/u_imem",
      "signals": "o_imem_req, o_imem_addr, i_imem_data"
    },
    {
      "id": "IRQ",
      "name": "Interrupt",
      "category": "custom",
      "active": "SoC -> u_core",
      "signals": "i_interrupt"
    },
    {
      "id": "APB",
      "name": "Peripheral bus",
      "category": "custom",
      "active": "u_biu <-> SoC",
      "signals": "o_paddr, o_pwdata, o_pwrite, o_psel, o_penable, o_pstrb, o_pprot, i_prdata, i_pready, i_pslverr"
    },
    {
      "id": "FLT",
      "name": "Sticky APB fault halt",
      "category": "custom",
      "active": "u_core -> SoC",
      "signals": "o_fault; high until synchronous reset"
    },
    {
      "id": "CBIU",
      "name": "Core to BIU lanes",
      "category": "custom",
      "active": "u_core <-> u_biu",
      "signals": "Core fetch PC/valid, response word and flush; local or APB data command, completion, data/error, and timer event"
    }
  ],
  "frame_interfaces": [
    "ROM",
    "IRQ",
    "APB",
    "FLT"
  ],
  "legend_note": "The ROM lane is inside BIU. APB4 remains external data only. A clock and synchronous reset serve the Core and both BIU paths.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 5-1. One Core with BIU ROM and APB4 data paths. Source: `figures/mrv_cpu.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

With `PARA_FETCH_VIA_BIU=0`, the top has the following connections. The direct path uses the same ROM adapter shown inside the BIU in Figure 5-1.

```mermaid
flowchart LR
    core[Core] <-->|Instruction request and response| adapter[ROM adapter]
    adapter <-->|ROM request and word| rom[On-chip ROM]
    core <-->|Data command and response| biu[BIU]
    biu <-->|External data| apb[APB4]
    biu <-->|Local data| local[Timer and IRQ window]
```

### 5.3 Transaction and dataflow

The current PC identifies the instruction in flight. Successful commit updates PC and the destination register, if any. The BIU holds one accepted memory command until response. Stores issue once. Interrupt entry occurs at a boundary before acceptance of the next instruction.

### 5.4 Invariants

There is one instruction, one fetch association and at most one APB transfer in flight. One descriptor owns each transfer. A discarded fetch never retires. An in-flight APB transfer is never displaced by an interrupt.

### 5.5 Execution register placement by profile

The overview shows the proposed internal stage boundaries for one instruction in flight with combinational ROM. The blue vertical markers are extra CPU payload registers. The final Commit edge writes the architectural PC or register file in every profile. CFG-M4 is the baseline schedule; its proposed D/X and X/C payload refinements for timing optimization still require synthesis and verification.

![Execution stage boundaries for single-cycle and multi-cycle modes](figures/execution_registers.svg)

~~~json
{
  "profiles": [
    {"mode":"CFG-S1","stages":["Fetch + Decode + Execute + Commit"],"registers":[]},
    {"mode":"CFG-M2","stages":["Fetch + Decode","Execute + Commit"],"registers":["D/X"]},
    {"mode":"CFG-M3","stages":["Fetch","Decode","Execute + Commit"],"registers":["F/D","D/X"]},
    {"mode":"CFG-M4","stages":["Fetch","Decode","Execute","Commit"],"registers":["F/D","D/X","X/C"]}
  ],
  "all_profiles": {"architectural_commit":"PC and register-file write enables","rom_macro":"Separate registered response at the ROM adapter, per DEC-001","apb":"Command and completion registers belong to the BIU"}
}
~~~

| Boundary | Implemented in | Payload captured on its closing edge | Consumer and required alignment |
|---|---|---|---|
| F/D, after instruction fetch | CFG-M3, CFG-M4 | 32-bit instruction and first register operand, with a stable PC association and validity | Read rs1 when the ROM word is accepted. Decode uses the same port to read rs2 on the next cycle. Reset or redirect invalidates the association. |
| D/X, after decode | CFG-M2, CFG-M3, CFG-M4 | Operation and writeback selectors, rs1 operand, destination, immediate and control metadata. M2 retains the rs2 index, while M3 and M4 retain its value. | M2 reads rs2 in Execute. M3 and M4 use both captured operands. APB receives the effective address and store data from the same instruction. |
| X/C, after execute | CFG-M4 | Result or effective address, write data, destination, control flags and four byte-equality flags for branches | Commit reduces the byte flags to resolve BEQ/BNE and qualifies a taken-branch alignment trap. An issued memory instruction holds its descriptor until BIU completion. |
| Architectural commit | All | PC, register write data and destination when enabled | Update once. Single-cycle has no F/D, D/X or X/C stage register. |
| ROM response and APB command/completion | Independently selected | Synchronous ROM response/valid association, and APB descriptor and response status | These are interface registers. They do not change the configured base stage count; they may add fetch or APB latency. See `10.3 and DEC-001/005. |

## 6. External interfaces and ports

### 6.1 Interface inventory

The CPU has clock/reset, asynchronous interrupt input, a fixed instruction-memory adapter interface, and one APB4 data-master interface. New port names are provisional where an open decision changes the interface.

### 6.2 Complete port list

| Port | Direction | Width | Clock domain | Signal type | Meaning | Reset / idle |
|---|---|---:|---|---|---|---|
| `i_clk_core` | Input | 1 | CLK-CORE | clock | Rising-edge CPU, ROM wrapper and APB clock | Platform clock |
| `i_rst_n_core` | Input | 1 | CLK-CORE | reset | Synchronous active-low CPU reset | Low during reset |
| `i_int_ext` | Input | PARA_IRQ_NUM | Asynchronous | level | External IRQ vector, independently synchronized and edge-captured | Low when inactive |
| `o_imem_addr` | Output | 32 | CLK-CORE | data, qualified by fetch request | Instruction byte address | Reset vector |
| `i_imem_data` | Input | 32 | CLK-CORE | data, valid at profile capture edge | Addressed instruction word | Ignored when unqualified |
| `o_imem_req` | Output | 1 | CLK-CORE | level | New. Qualifies instruction address | Low |
| `o_apb_paddr` | Output | 32 | CLK-CORE | data, qualified by select | APB byte address | Zero after reset |
| `o_apb_pwdata` | Output | 32 | CLK-CORE | data, qualified by selected write | APB write word | Zero after reset |
| `i_apb_prdata` | Input | 32 | CLK-CORE | data, valid on successful read completion | APB read word | Ignored otherwise |
| `o_apb_pwrite` | Output | 1 | CLK-CORE | level | Write direction | Low after reset |
| `o_apb_psel` | Output | 1 | CLK-CORE | level | Selects APB endpoint | Low |
| `o_apb_penable` | Output | 1 | CLK-CORE | level | Qualifies APB ACCESS | Low |
| `i_apb_pready` | Input | 1 | CLK-CORE | level | Completes selected ACCESS | Ignored outside ACCESS |
| `o_apb_pstrb` | Output | 4 | CLK-CORE | data, qualified by select | New. Byte strobes for full-word stores | Zero on read and reset |
| `o_apb_pprot` | Output | 3 | CLK-CORE | static | New. SoC-approved APB protection attributes | Configured constant |
| `i_apb_pslverr` | Input | 1 | CLK-CORE | level | APB error. Sample only with selected ACCESS and PREADY. Tie low at integration if the completer has no error output. | Ignored elsewhere |
| `o_sts_fault` | Output | 1 | CLK-CORE | level | Sticky APB fault halt. High after the Core consumes the matching error response. | Low after sampled reset |

### 6.3 Protocol behavior

The physical top uses the VLSIT names in §6.2. Existing state views and timing drawings use logical signal aliases from the earlier specification. APB aliases gain the apb group prefix at the pin boundary. The other boundary aliases resolve to `i_clk_core`, `i_rst_n_core`, `i_int_ext` and `o_sts_fault`. They refer to the same sampled events and transfer semantics.


REF-001 ``3.1, 3.3 and 4.1 define SETUP and ACCESS. SETUP uses select high and enable low. ACCESS follows on the next rising edge. The completion edge has `o_psel && o_penable && i_pready`. Address, direction, strobes, protection and applicable write data remain stable through the completion edge. `PSTRB` is `4'b1111` on a full-word write and zero on a read. `PPROT[2]` indicates a data access for every CPU APB transfer. The SoC shall approve the privilege/security attribute constants. See REF-001 §§3.2, 3.4 and 3.5.

The instruction ROM interface is project-defined. The ROM map determines base and size. Convert an aligned byte address to a word index by subtracting the base then shifting right by two. Reject out-of-range addresses before index truncation. Unmapped response policy and implementation of the CPU-visible diagnostic remain open.

### 6.4 Interrupts and events

The external vector has PARA_IRQ_NUM independent active-high edge inputs. Synchronize each asynchronous input with two stages and retain one raw pending bit per source. Further edges while pending coalesce. A new captured edge concurrent with consumption of an old event keeps pending set. The optional timer expiry source is a local level, cleared by timer reload or cancel, and does not require a synchronizer.

Platform machine interrupt cause numbers are 16 through 15 + PARA_IRQ_NUM for external sources, with optional timer cause 16 + PARA_IRQ_NUM. IRQ0 is highest, and the timer source is lowest. A local firmware-owned window qualifies delivery to mip by priority and depth. The window excludes equal/lower priority in a handler and withholds additional deliveries at PARA_IRQ_NEST_DEPTH while keeping the raw event pending. mie controls individual cause enables, and mstatus.MIE controls M-mode trap entry. Synchronous traps enter mtvec.BASE. In direct mode IRQs enter BASE; in vectored mode they enter BASE + 4 × cause. Only the selected IRQ event is consumed on trap admission.

Trap entry saves the next unexecuted PC to mepc for an interrupt, updates mcause and applies standard mstatus MIE/MPIE semantics. It never writes x1. The handler saves its needed CSRs and clobbered registers and sets the active window before enabling higher-priority preemption. It restores the prior window with MIE clear before MRET. The CPU has no hidden PC/context stack. A matching APB error and reset retain their defined priorities over interrupt entry.

## 7. Clock, reset, and power

### 7.1 Clock domains

| Domain | Clock | Intended frequency | Function |
|---|---|---:|---|
| CLK-CORE | `i_clk` | 800 MHz | CPU, instruction adapter, APB interface |

### 7.2 CDC and RDC

Clock-Domain Crossing (CDC) applies independently to each asynchronous bit of `i_interrupt` before the first synchronizer stage. Time subsequent synchronizer stages. APB and the CPU-facing instruction adapter use CLK-CORE. Review Reset-Domain Crossing (RDC) if the platform resets the ROM wrapper or bridge independently.

### 7.3 Reset domains and sequencing

Sample active-low reset on rising edges. Reset takes priority over commit, pending interrupt admission, and CPU acceptance of any outstanding ROM response. Invalidate fetch association and return PC to boot. The bridge and endpoint own an external side effect that already occurred, including at a reset/PREADY collision unless the platform reset protocol suppresses it.

### 7.4 Power intent (if applicable)

The CPU, boot ROM and bridge completion path remain powered while controlled domains change state. External hardware performs isolation, retention and power sequencing. Firmware follows the platform's approved order and checks acknowledgements.

## 8. Parameters and elaboration configurations

| Parameter | Type | Default | Legal values and effect |
|---|---|---|---|
| `PARA_RESET_VECTOR` | 32-bit unsigned | 0x00001000 | Word-aligned mapped boot entry |
| `PARA_INT_VECTOR` | 12-bit unsigned | 0x100 | Word-aligned entry in the configured ROM window. Initializes the mtvec base in direct mode at reset. |
| `PARA_MULTI_CYCLE` | 1 bit | 0 | Select single-cycle or multi-cycle |
| `PARA_MULTI_CYCLES` | 32-bit unsigned | 4 | 2, 3 or 4 when enabled |
| `PARA_FETCH_VIA_BIU` | 1 bit | 1 | `1` selects the dedicated BIU instruction lane. `0` connects the Core directly to the ROM adapter at the top. The unused route is omitted at elaboration. |
| `PARA_ROM_SYNC` | 1 bit | 0 | `0` selects combinational ROM. `1` selects a synchronous ROM macro and requires `PARA_MULTI_CYCLE=1` with a legal count of 2, 3 or 4. The same constraint applies to both values of `PARA_FETCH_VIA_BIU`. |
| `PARA_IRQ_NUM` | 32-bit unsigned | 4 | 1–8 external sources; width of i_interrupt |
| `PARA_IRQ_NEST_DEPTH` | 32-bit unsigned | 2 | 1 through the minimum of 4 and total implemented IRQ source count; an incompatible override is illegal |
| `PARA_TIMER_W` | 32-bit unsigned | 20 | 1–32 elaboration-selected counter bits. Only low PARA_TIMER_W bits of the 32-bit MMIO command are effective. |
| `PARA_TIMER_DIV` | 32-bit unsigned | 800 | Positive number of i_clk cycles per tick; 1 is divider bypass |
| `PARA_TIMER_IRQ_EN` | 1 bit | 1 | Enables one additional platform cause for expiry |
| `PARA_LOCAL_BASE` | 32-bit unsigned | Integration choice open (DEC-010) | Aligned, non-overlapping local MMIO aperture |
| `PARA_APB_PPROT` | 3-bit unsigned | Pending DEC-008 | Static protection value for external APB data accesses |

The control profile fixes 16 architectural register addresses and all 16 listed encodings. PARA_COMPACT_REGS and PARA_BIT_IMM are legacy baseline selectors rather than control-profile options. Reset vectors, vector table span and memory windows must be checked with the selected firmware. The parameters do not select runtime scheduling.

## 9. Data representation and arithmetic

The instruction word remains 32 bits and IALIGN is 32. The control profile implements 16 named, standard encodings with x0 hardwired to zero and x1–x15 writable. It is not a full RV32E, Zicsr, Zbs or privileged-profile compliance claim. Firmware must be checked after link, including aliases and startup code. For this build, unsupported instructions and any encodings explicitly addressing x16–x31 are rejected with an illegal-instruction trap rather than a silent PC advance. Data buses and address arithmetic are 32 bits, with wrap implemented by truncating the full sum. Aligned word loads/stores are supported; misaligned operands trap before bus issue.

### 9.1 Instruction set

| Instruction | Origin | Opcode [6:0] | Match fields | Function |
|---|---|---|---|---|
| LUI | Retained | 0110111 | U-format | Upper immediate |
| ADDI | Retained | 0010011 | funct3=000 | Sign-extended add immediate |
| LW | Retained | 0000011 | funct3=010 | Aligned word load |
| SW | Retained | 0100011 | funct3=010 | Aligned word store |
| BEQ | Retained | 1100011 | funct3=000 | Branch if equal |
| BNE | Retained | 1100011 | funct3=001 | Branch if unequal |
| JAL | Retained | 1101111 | J-format | PC-relative jump and link |
| JALR | Retained, corrected | 1100111 | funct3=000 | Indirect jump, clear bit 0 only, then check alignment |
| BSETI | Retained Zbs | 0010011 | funct3=001; funct7=0010100 | Set indexed register bit |
| BCLRI | Retained Zbs | 0010011 | funct3=001; funct7=0100100 | Clear indexed register bit |
| BEXTI | Retained Zbs | 0010011 | funct3=101; funct7=0100100 | Extract indexed bit to bit zero |
| CSRRW | Added Zicsr | 1110011 | funct3=001 | Atomic CSR replacement |
| CSRRS | Added Zicsr | 1110011 | funct3=010 | Atomic CSR bit set; rs1=x0 reads only |
| CSRRC | Added Zicsr | 1110011 | funct3=011 | Atomic CSR bit clear; rs1=x0 reads only |
| MRET | Added machine | 1110011 | 0x30200073 | Return to mepc and update mstatus per standard |
| WFI | Added machine | 1110011 | 0x10500073 | Retire at next PC and permit Core to park until wake |

The eight baseline encodings excluded from this build are ADD, SUB, AND, OR, ANDI, ORI, AUIPC and BINVI. JALR clears bit 0; a still-misaligned target traps on the jump without link write. Taken branch/JAL alignment is also checked. The BSETI/BCLRI operations update a register, not a peripheral atomically. Firmware uses peripheral SET/CLR aliases when supported and avoids read-modify-write on side-effecting locations.

WFI may resume for a supported wake event without immediately taking a trap. A locally enabled pending interrupt can wake it independently of global MIE. CFG-S1 uses the same parked and wake behavior with a hold bit instead of extra execution stages. The boundary applies normal trap eligibility after wake. Timer expiry can wake WFI through the optional local IRQ source when locally enabled. Software must recheck its wait condition. An already-eligible interrupt at a fetch boundary takes priority over admitting WFI.

## 10. Detailed functional behavior

### 10.1 Modes and state transitions

The state views below use rising-edge transitions and synchronous reset. The exact predicates are embedded as JSON and stored in the editable **CONDITION_MAPPING** tabs. Section 10.3.1 maps the four fetch configurations to the combinational decision or the route-specific macro FSM and shows the sampled reset and interrupt waveforms. See [Core state and priority tables](modules/M01_m_vlsit_mrv_cpu_core.md#7-fsms), [ROM adapter states](modules/M02_m_vlsit_mrv_cpu_imem.md#7-fsms), and [BIU state and handoff table](modules/M06_m_vlsit_mrv_cpu_biu.md#7-fsms).

The Core admits a qualified machine IRQ at the instruction boundary, records the standard trap CSRs, and invalidates any old fetch association. A synchronized edge during execute or APB wait sets that source pending without ending the in-flight instruction. WFI has a parked state and wakes to the next-PC boundary. A higher-priority source is eligible only after the handler has saved context, configured the IRQ window and enabled MIE. At APB error completion, normal retirement and load writeback are suppressed. A matched BIU error enters FAULT, holds the faulting PC and asserts o_fault. Reset takes priority over fault entry. The BIU encodes only IDLE, SETUP and ACCESS. A registered response-valid bit carries completion while the bus is IDLE, preserving the existing status-consumption edge. The ROM state view applies to the synchronous adapter in either route. References to BIU fetch in the Core state figures denote the selected instruction handshake. The IRQ-window and timer diagrams show local control transitions and are independent of the CPU schedule.

| Finite-State Machine (FSM) | State | Function and transition |
|---|---|---|
| Execution scheduler | Boundary / Fetch | Reset enters boundary. A pending interrupt redirects at boundary before accepting an instruction. Otherwise start fetch. |
| Execution scheduler | Decode | Latch operand/control payload if required by the selected schedule. Advance to execute. |
| Execution scheduler | Execute | Evaluate ALU and target. Capture result if the profile has a following commit stage. |
| Execution scheduler | Commit / APB wait | Stall on outstanding APB. Retire exactly once on successful completion. Return to boundary. |
| Execution scheduler | WFI parked | Hold next PC with no new fetch or APB request. Wake on an eligible local event, then evaluate standard interrupt admission. |
| Execution scheduler | Fault halt | Enter on matched BIU error, hold the faulting PC, assert o_fault and suppress architectural commit. Hold until reset. |
| Instruction adapter | Idle / Pending / Consume | Take an enabled address, associate the response, and expose it once. Reset or redirect discards stale association. |
| APB BIU encoded FSM | IDLE / SETUP / ACCESS | Capture a command, assert SETUP, enter ACCESS and hold until ready. Then enter IDLE and set response-valid. Response-valid blocks admission until its owning Core instruction consumes it. |
| Timer logical views | IDLE / COUNT / EXPIRE | Derived from count and sticky-expired. No encoded timer FSM. |
| ROM adapter logical views | IDLE / PENDING / VALID | Derived from pending and buffered-valid bits plus a discard bit. No separate enum register. |
| IRQ window logical views | THREAD / HANDLER | Derived from the configured active depth and priority. No separate local control FSM. |

On the same edge, priority is reset, an accepted error for the current operation, normal retirement, then interrupt admission at the next instruction boundary. A high interrupt level alone does not produce repeated entries. Formal FSM names and editable views follow final scheduling decisions.

<!-- FSM-DIAGRAM:core_2c -->
![Core 2 cycles: BIU fetch, trap and WFI wake](figures/fsm/fsm_core_2c.svg)

```json
{
  "page_name": "FSM_CORE_2C",
  "out_name": "fsm_core_2c.drawio",
  "function": "Core 2-cycle schedule (FDEC / XCOMMIT)",
  "initial": "ENUM_ST_FDEC",
  "reset": {
    "signal": "i_rst_n",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_FDEC",
      "conditional_exit": true,
      "hold_conditions": [
        "IRQ or BIU fetch wait"
      ]
    },
    {
      "name": "ENUM_ST_XCOMMIT",
      "conditional_exit": true,
      "hold_conditions": [
        "APB wait"
      ]
    },
    {
      "name": "ENUM_ST_FAULT",
      "conditional_exit": true,
      "hold_conditions": [
        "Hold fault"
      ]
    },
    {
      "name": "ENUM_ST_WFI",
      "conditional_exit": true,
      "hold_conditions": [
        "Wait for wake"
      ]
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_FDEC",
      "dst": "ENUM_ST_FDEC",
      "label": "IRQ or BIU fetch wait",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_FDEC",
      "dst": "ENUM_ST_XCOMMIT",
      "label": "Instruction accepted",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_XCOMMIT",
      "dst": "ENUM_ST_XCOMMIT",
      "label": "APB wait",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_XCOMMIT",
      "dst": "ENUM_ST_FDEC",
      "label": "Normal retire",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_FAULT",
      "dst": "ENUM_ST_FAULT",
      "label": "Hold fault",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_XCOMMIT",
      "dst": "ENUM_ST_FAULT",
      "label": "BIU error: halt",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_XCOMMIT",
      "dst": "ENUM_ST_WFI",
      "label": "Retire WFI and park",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_WFI",
      "dst": "ENUM_ST_WFI",
      "label": "Wait for wake",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WFI",
      "dst": "ENUM_ST_FDEC",
      "label": "Wake at next PC",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "IRQ or BIU fetch wait",
      "expression": "i_rst_n && (w_irq_take || !w_biu_inst_valid)"
    },
    {
      "label": "Instruction accepted",
      "expression": "i_rst_n && !w_irq_take && w_biu_inst_valid"
    },
    {
      "label": "APB wait",
      "expression": "i_rst_n && w_mem && !w_biu_done"
    },
    {
      "label": "Normal retire",
      "expression": "i_rst_n && (!w_mem || (w_biu_done && !w_biu_err)) && !w_wfi_park && !w_sync_trap"
    },
    {
      "label": "Hold fault",
      "expression": "i_rst_n"
    },
    {
      "label": "BIU error: halt",
      "expression": "i_rst_n && reg_state == ENUM_ST_XCOMMIT && w_mem && w_biu_done && w_biu_err"
    },
    {
      "label": "Retire WFI and park",
      "expression": "i_rst_n && w_is_wfi && !w_local_wake && !w_sync_trap"
    },
    {
      "label": "Wait for wake",
      "expression": "i_rst_n && !w_local_wake"
    },
    {
      "label": "Wake at next PC",
      "expression": "i_rst_n && w_local_wake"
    }
  ],
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_FDEC",
      "expression": "!i_rst_n",
      "note": "Synchronous at the rising edge; priority over all other actions."
    },
    {
      "id": "G2",
      "source": "ACTIVE INSTRUCTION",
      "destination": "ENUM_ST_FDEC",
      "expression": "i_rst_n && w_sync_trap && !w_biu_fault",
      "note": "Take the synchronous machine trap without normal retire. Reset and matched APB fatal error retain priority."
    }
  ],
  "layout": {
    "margin": 150
  }
}
```

*Figure 10-1. Core 2 cycles: BIU fetch, trap and WFI wake. Source: `figures/fsm/fsm_core_2c.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:core_2c -->

<!-- FSM-DIAGRAM:core_3c -->
![Core 3 cycles: BIU fetch, trap and WFI wake](figures/fsm/fsm_core_3c.svg)

```json
{
  "page_name": "FSM_CORE_3C",
  "out_name": "fsm_core_3c.drawio",
  "function": "Core 3-cycle schedule (FETCH / DECODE / XCOMMIT)",
  "initial": "ENUM_ST_FETCH",
  "reset": {
    "signal": "i_rst_n",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_FETCH",
      "conditional_exit": true,
      "hold_conditions": [
        "IRQ or BIU fetch wait"
      ]
    },
    {
      "name": "ENUM_ST_DECODE",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_XCOMMIT",
      "conditional_exit": true,
      "hold_conditions": [
        "APB wait"
      ]
    },
    {
      "name": "ENUM_ST_FAULT",
      "conditional_exit": true,
      "hold_conditions": [
        "Hold fault"
      ]
    },
    {
      "name": "ENUM_ST_WFI",
      "conditional_exit": true,
      "hold_conditions": [
        "Wait for wake"
      ]
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_FETCH",
      "dst": "ENUM_ST_FETCH",
      "label": "IRQ or BIU fetch wait",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_FETCH",
      "dst": "ENUM_ST_DECODE",
      "label": "Instruction accepted",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_DECODE",
      "dst": "ENUM_ST_XCOMMIT",
      "label": "Decode captured",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_XCOMMIT",
      "dst": "ENUM_ST_XCOMMIT",
      "label": "APB wait",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_XCOMMIT",
      "dst": "ENUM_ST_FETCH",
      "label": "Normal retire",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_FAULT",
      "dst": "ENUM_ST_FAULT",
      "label": "Hold fault",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_XCOMMIT",
      "dst": "ENUM_ST_FAULT",
      "label": "BIU error: halt",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_XCOMMIT",
      "dst": "ENUM_ST_WFI",
      "label": "Retire WFI and park",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_WFI",
      "dst": "ENUM_ST_WFI",
      "label": "Wait for wake",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WFI",
      "dst": "ENUM_ST_FETCH",
      "label": "Wake at next PC",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "IRQ or BIU fetch wait",
      "expression": "i_rst_n && (w_irq_take || !w_biu_inst_valid)"
    },
    {
      "label": "Instruction accepted",
      "expression": "i_rst_n && !w_irq_take && w_biu_inst_valid"
    },
    {
      "label": "Decode captured",
      "expression": "i_rst_n"
    },
    {
      "label": "APB wait",
      "expression": "i_rst_n && w_mem && !w_biu_done"
    },
    {
      "label": "Normal retire",
      "expression": "i_rst_n && (!w_mem || (w_biu_done && !w_biu_err)) && !w_wfi_park && !w_sync_trap"
    },
    {
      "label": "Hold fault",
      "expression": "i_rst_n"
    },
    {
      "label": "BIU error: halt",
      "expression": "i_rst_n && reg_state == ENUM_ST_XCOMMIT && w_mem && w_biu_done && w_biu_err"
    },
    {
      "label": "Retire WFI and park",
      "expression": "i_rst_n && w_is_wfi && !w_local_wake && !w_sync_trap"
    },
    {
      "label": "Wait for wake",
      "expression": "i_rst_n && !w_local_wake"
    },
    {
      "label": "Wake at next PC",
      "expression": "i_rst_n && w_local_wake"
    }
  ],
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_FETCH",
      "expression": "!i_rst_n",
      "note": "Synchronous at the rising edge; priority over all other actions."
    },
    {
      "id": "G2",
      "source": "ACTIVE INSTRUCTION",
      "destination": "ENUM_ST_FETCH",
      "expression": "i_rst_n && w_sync_trap && !w_biu_fault",
      "note": "Take the synchronous machine trap without normal retire. Reset and matched APB fatal error retain priority."
    }
  ],
  "layout": {
    "margin": 150
  }
}
```

*Figure 10-2. Core 3 cycles: BIU fetch, trap and WFI wake. Source: `figures/fsm/fsm_core_3c.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:core_3c -->

<!-- FSM-DIAGRAM:core_4c -->
![Core 4 cycles: BIU fetch, trap and WFI wake](figures/fsm/fsm_core_4c.svg)

```json
{
  "page_name": "FSM_CORE_4C",
  "out_name": "fsm_core_4c.drawio",
  "function": "Core 4-cycle schedule (FETCH / DECODE / EXEC / COMMIT)",
  "initial": "ENUM_ST_FETCH",
  "reset": {
    "signal": "i_rst_n",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_FETCH",
      "conditional_exit": true,
      "hold_conditions": [
        "IRQ or BIU fetch wait"
      ]
    },
    {
      "name": "ENUM_ST_DECODE",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_EXEC",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_COMMIT",
      "conditional_exit": true,
      "hold_conditions": [
        "APB wait"
      ]
    },
    {
      "name": "ENUM_ST_FAULT",
      "conditional_exit": true,
      "hold_conditions": [
        "Hold fault"
      ]
    },
    {
      "name": "ENUM_ST_WFI",
      "conditional_exit": true,
      "hold_conditions": [
        "Wait for wake"
      ]
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_FETCH",
      "dst": "ENUM_ST_FETCH",
      "label": "IRQ or BIU fetch wait",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_FETCH",
      "dst": "ENUM_ST_DECODE",
      "label": "Instruction accepted",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_DECODE",
      "dst": "ENUM_ST_EXEC",
      "label": "Decode captured",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_EXEC",
      "dst": "ENUM_ST_COMMIT",
      "label": "Result captured",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_COMMIT",
      "dst": "ENUM_ST_COMMIT",
      "label": "APB wait",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_COMMIT",
      "dst": "ENUM_ST_FETCH",
      "label": "Normal retire",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_FAULT",
      "dst": "ENUM_ST_FAULT",
      "label": "Hold fault",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_COMMIT",
      "dst": "ENUM_ST_FAULT",
      "label": "BIU error: halt",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_COMMIT",
      "dst": "ENUM_ST_WFI",
      "label": "Retire WFI and park",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_WFI",
      "dst": "ENUM_ST_WFI",
      "label": "Wait for wake",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WFI",
      "dst": "ENUM_ST_FETCH",
      "label": "Wake at next PC",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "IRQ or BIU fetch wait",
      "expression": "i_rst_n && (w_irq_take || !w_biu_inst_valid)"
    },
    {
      "label": "Instruction accepted",
      "expression": "i_rst_n && !w_irq_take && w_biu_inst_valid"
    },
    {
      "label": "Decode captured",
      "expression": "i_rst_n"
    },
    {
      "label": "Result captured",
      "expression": "i_rst_n"
    },
    {
      "label": "APB wait",
      "expression": "i_rst_n && w_mem && !w_biu_done"
    },
    {
      "label": "Normal retire",
      "expression": "i_rst_n && (!w_mem || (w_biu_done && !w_biu_err)) && !w_wfi_park && !w_sync_trap"
    },
    {
      "label": "Hold fault",
      "expression": "i_rst_n"
    },
    {
      "label": "BIU error: halt",
      "expression": "i_rst_n && reg_state == ENUM_ST_COMMIT && w_mem && w_biu_done && w_biu_err"
    },
    {
      "label": "Retire WFI and park",
      "expression": "i_rst_n && w_is_wfi && !w_local_wake && !w_sync_trap"
    },
    {
      "label": "Wait for wake",
      "expression": "i_rst_n && !w_local_wake"
    },
    {
      "label": "Wake at next PC",
      "expression": "i_rst_n && w_local_wake"
    }
  ],
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_FETCH",
      "expression": "!i_rst_n",
      "note": "Synchronous at the rising edge; priority over all other actions."
    },
    {
      "id": "G2",
      "source": "ACTIVE INSTRUCTION",
      "destination": "ENUM_ST_FETCH",
      "expression": "i_rst_n && w_sync_trap && !w_biu_fault",
      "note": "Take the synchronous machine trap without normal retire. Reset and matched APB fatal error retain priority."
    }
  ],
  "layout": {
    "margin": 150
  }
}
```

*Figure 10-3. Core 4 cycles: BIU fetch, trap and WFI wake. Source: `figures/fsm/fsm_core_4c.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:core_4c -->

<!-- FSM-DIAGRAM:rom_adapter -->
![BIU synchronous ROM lane and stale-response suppression](figures/fsm/fsm_fetch_biu_macro.svg)

```json
{
  "page_name": "FSM_FETCH_BIU_MACRO",
  "out_name": "fsm_fetch_biu_macro.drawio",
  "function": "BIU fetch with synchronous ROM macro",
  "initial": "ENUM_ST_IDLE",
  "reset": {
    "signal": "i_rst_n",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_IDLE",
      "conditional_exit": true,
      "hold_conditions": [
        "No fetch"
      ]
    },
    {
      "name": "ENUM_ST_PENDING",
      "conditional_exit": true,
      "hold_conditions": [
        "Await macro"
      ]
    },
    {
      "name": "ENUM_ST_VALID",
      "conditional_exit": true,
      "hold_conditions": [
        "Core wait"
      ]
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_IDLE",
      "dst": "ENUM_ST_IDLE",
      "label": "No fetch",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_IDLE",
      "dst": "ENUM_ST_PENDING",
      "label": "Request accepted",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_PENDING",
      "dst": "ENUM_ST_PENDING",
      "label": "Await macro",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_PENDING",
      "dst": "ENUM_ST_VALID",
      "label": "Buffer response",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_PENDING",
      "dst": "ENUM_ST_IDLE",
      "label": "Consume or drop",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_VALID",
      "dst": "ENUM_ST_VALID",
      "label": "Core wait",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_VALID",
      "dst": "ENUM_ST_IDLE",
      "label": "Consume or flush",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "No fetch",
      "expression": "i_rst_n && !w_req_accept"
    },
    {
      "label": "Request accepted",
      "expression": "i_rst_n && w_req_accept"
    },
    {
      "label": "Await macro",
      "expression": "i_rst_n && !w_macro_rsp"
    },
    {
      "label": "Buffer response",
      "expression": "i_rst_n && w_macro_rsp && !w_discard && !i_flush && !w_inst_take"
    },
    {
      "label": "Consume or drop",
      "expression": "i_rst_n && w_macro_rsp && (w_discard || i_flush || w_inst_take)"
    },
    {
      "label": "Core wait",
      "expression": "i_rst_n && !i_flush && !w_inst_take"
    },
    {
      "label": "Consume or flush",
      "expression": "i_rst_n && (w_inst_take || i_flush)"
    }
  ],
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_IDLE",
      "expression": "!i_rst_n",
      "note": "Reset wins at the sampled rising edge. Clear the association and buffer. Reject a coincident macro word and suppress IRQ admission."
    }
  ],
  "layout": {
    "margin": 150
  }
}
```

*Figure 10-4. BIU synchronous ROM lane and stale-response suppression. Source: `figures/fsm/fsm_fetch_biu_macro.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:rom_adapter -->

<!-- FSM-DIAGRAM:apb4_biu -->
![APB4 BIU three phases with registered response-valid handoff](figures/fsm/fsm_apb4_biu.svg)

```json
{
  "page_name": "FSM_APB4_BIU",
  "out_name": "fsm_apb4_biu.drawio",
  "function": "APB4 three-phase controller with registered response-valid handoff",
  "initial": "ENUM_ST_IDLE",
  "reset": {
    "signal": "i_rst_n",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_IDLE",
      "conditional_exit": true,
      "hold_conditions": [
        "No new command"
      ]
    },
    {
      "name": "ENUM_ST_SETUP",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_ACCESS",
      "conditional_exit": true,
      "hold_conditions": [
        "APB wait"
      ]
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_IDLE",
      "dst": "ENUM_ST_IDLE",
      "label": "No new command",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_IDLE",
      "dst": "ENUM_ST_SETUP",
      "label": "Command accepted",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SETUP",
      "dst": "ENUM_ST_ACCESS",
      "label": "Begin access",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_ACCESS",
      "dst": "ENUM_ST_ACCESS",
      "label": "APB wait",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ACCESS",
      "dst": "ENUM_ST_IDLE",
      "label": "Capture response",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "No new command",
      "expression": "i_rst_n && !w_cmd_accept"
    },
    {
      "label": "Command accepted",
      "expression": "i_rst_n && !reg_rsp_pending && w_cmd_accept"
    },
    {
      "label": "Begin access",
      "expression": "i_rst_n"
    },
    {
      "label": "APB wait",
      "expression": "i_rst_n && !i_pready"
    },
    {
      "label": "Capture response",
      "expression": "i_rst_n && i_pready"
    }
  ],
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_IDLE",
      "expression": "!i_rst_n",
      "note": "Reset clears APB control and response-valid. In IDLE a pending response blocks new command admission until consumed."
    }
  ],
  "layout": {
    "margin": 150
  }
}
```

*Figure 10-5. APB4 BIU three phases with registered response-valid handoff. Source: `figures/fsm/fsm_apb4_biu.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:apb4_biu -->

<!-- FSM-DIAGRAM:irq_window -->
![Firmware-controlled nested IRQ admission window](figures/fsm/fsm_irq_window.svg)

```json
{
  "page_name": "FSM_IRQ_WINDOW",
  "out_name": "fsm_irq_window.drawio",
  "function": "Nested interrupt admission window",
  "initial": "ENUM_ST_IRQ_THREAD",
  "reset": {
    "signal": "i_rst_n",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_IRQ_THREAD",
      "conditional_exit": true,
      "hold_conditions": [
        "Thread window unchanged"
      ]
    },
    {
      "name": "ENUM_ST_IRQ_HANDLER",
      "conditional_exit": true,
      "hold_conditions": [
        "Hold or update handler window"
      ]
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_IRQ_THREAD",
      "dst": "ENUM_ST_IRQ_THREAD",
      "label": "Thread window unchanged",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_IRQ_THREAD",
      "dst": "ENUM_ST_IRQ_HANDLER",
      "label": "Open handler window",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_IRQ_HANDLER",
      "dst": "ENUM_ST_IRQ_HANDLER",
      "label": "Hold or update handler window",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_IRQ_HANDLER",
      "dst": "ENUM_ST_IRQ_THREAD",
      "label": "Restore thread window",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "Thread window unchanged",
      "expression": "i_rst_n && !w_window_write_nonzero"
    },
    {
      "label": "Open handler window",
      "expression": "i_rst_n && w_window_write_nonzero"
    },
    {
      "label": "Hold or update handler window",
      "expression": "i_rst_n && !w_window_write_zero"
    },
    {
      "label": "Restore thread window",
      "expression": "i_rst_n && w_window_write_zero"
    }
  ],
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_IRQ_THREAD",
      "expression": "!i_rst_n",
      "note": "Clear the window, raw pending bits and synchronizer state."
    }
  ],
  "layout": {
    "margin": 150
  }
}
```

*Figure 10-6. Firmware-controlled nested IRQ admission window. Source: `figures/fsm/fsm_irq_window.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:irq_window -->

<!-- FSM-DIAGRAM:internal_timer -->
![BIU local timer: start, prescaled expiry and cancel](figures/fsm/fsm_internal_timer.svg)

```json
{
  "page_name": "FSM_INTERNAL_TIMER",
  "out_name": "fsm_internal_timer.drawio",
  "function": "Internal one-shot timer",
  "initial": "ENUM_ST_TMR_IDLE",
  "reset": {
    "signal": "i_rst_n",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_TMR_IDLE",
      "conditional_exit": true,
      "hold_conditions": [
        "Disarmed"
      ]
    },
    {
      "name": "ENUM_ST_TMR_COUNT",
      "conditional_exit": true,
      "hold_conditions": [
        "Count or hold"
      ]
    },
    {
      "name": "ENUM_ST_TMR_EXPIRE",
      "conditional_exit": true,
      "hold_conditions": [
        "Expiry held"
      ]
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_TMR_IDLE",
      "dst": "ENUM_ST_TMR_IDLE",
      "label": "Disarmed",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TMR_COUNT",
      "dst": "ENUM_ST_TMR_COUNT",
      "label": "Count or hold",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TMR_COUNT",
      "dst": "ENUM_ST_TMR_EXPIRE",
      "label": "Last prescaled tick",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TMR_EXPIRE",
      "dst": "ENUM_ST_TMR_EXPIRE",
      "label": "Expiry held",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "Disarmed",
      "expression": "i_rst_n && !w_timer_write"
    },
    {
      "label": "Count or hold",
      "expression": "i_rst_n && !w_timer_write && !(w_tick && w_count_is_one)"
    },
    {
      "label": "Last prescaled tick",
      "expression": "i_rst_n && !w_timer_write && w_tick && w_count_is_one"
    },
    {
      "label": "Expiry held",
      "expression": "i_rst_n && !w_timer_write"
    }
  ],
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_TMR_IDLE",
      "expression": "!i_rst_n",
      "note": "Clear divider, count and expiry."
    },
    {
      "id": "G2",
      "source": "ANY STATE",
      "destination": "ENUM_ST_TMR_COUNT",
      "expression": "i_rst_n && w_timer_write && w_ticks_nonzero",
      "note": "Load count and restart divider before applying a tick."
    },
    {
      "id": "G3",
      "source": "ANY STATE",
      "destination": "ENUM_ST_TMR_IDLE",
      "expression": "i_rst_n && w_timer_write && !w_ticks_nonzero",
      "note": "Cancel and clear expiry before applying a tick."
    }
  ],
  "layout": {
    "margin": 150
  }
}
```

*Figure 10-7. BIU local timer: start, prescaled expiry and cancel. Source: `figures/fsm/fsm_internal_timer.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:internal_timer -->

#### Encoded controller budget

The target is at most **two explicitly encoded control FSMs per multi-cycle elaboration**: one execution scheduler with the selected 2/3/4 schedule, and one APB phase controller. Single-cycle has no execution phase enum and uses the same APB phase controller plus local park/fault flags. This budget counts explicit control enum registers. The valid/pending, count and priority storage still exists and contributes to area. The parallel diagrams in this section describe observable states and do not imply separate state encodings.

The ROM lane allows one outstanding request. A pending bit, sticky discard for any killed outstanding request, and optional buffered-word valid represent the logical control. Direct delivery of a matched response is allowed when ready. IRQ admission uses the stored window/depth, per-source pending bits and combinational eligibility/priority. The only cross-path actions are defined handshakes, redirects and reset, so APB wait cannot block the internal timer.

### 10.2 Operations

| Operation ID | Operation | Observable contract |
|---|---|---|
| OP-01 | Boot and reset | Restart at reset vector, clear local pending state |
| OP-02 | Combinational ROM fetch | Qualify the ROM word and deliver directly when timing allows, without external APB traffic |
| OP-03 | Synchronous ROM macro fetch | Track at most one request and consume its matched response or discard it after reset or redirect |
| OP-04 | Non-memory instruction | Commit once after the selected base schedule and any fetch overhead |
| OP-05 | Branch and JALR | Correct target, link and cancellation of stale response |
| OP-06 | APB read | Sample successful data once, then commit it |
| OP-07 | APB write | Issue one full-word command |
| OP-08 | Wait or bus error | Hold the APB command during wait. On accepted error, suppress normal retirement and halt at the faulting PC until reset. |
| OP-09 | Vectored IRQ and nested MRET | Save standard trap state, allow higher-priority admission within the configured window, and restore context in firmware |
| OP-10 | Reset with transfer active | Flush local CPU, fetch and BIU state |
| OP-11 | Local timer start, delay, expiry and cancel | Prescale and count independently of instruction progress; expiry sticks and optionally requests a local IRQ |
| OP-12 | Timeout firmware and WFI | Branch on local timer status or park until a qualified local wake. A software timeout does not cancel a stalled APB transfer. |

### 10.3 Cycle-level behavior

Each cycle interval ends at its named rising edge. Combinational ROM is consumed at the end of the first qualified fetch interval. A synchronous macro request visible before $E_1$ is sampled at $E_1$. Data appears after $E_1$ and the CPU may sample at $E_2$. The adapter may forward the matched macro word to Core capture at $E_2$, or buffer one word if Core is not ready. A redirect invalidates the association and drains the old response; the Core may not accept it. A one-in-flight design without prefetch adds one interval over the combinational request path. For a given ROM timing profile, route selection adds no fetch cycles and inserts no route-specific register. External APB remains available for data. See §13.4 for the four-way comparison. This macro timing applies to CFG-M2, CFG-M3 and CFG-M4 on both fetch routes per DEC-001.

| Profile, combinational ROM | Cycle 1 | Cycle 2 | Cycle 3 | Cycle 4 |
|---|---|---|---|---|
| CFG-S1 | Fetch, decode, execute and commit | — | — | — |
| CFG-M2 | Fetch and decode | Execute and commit | — | — |
| CFG-M3 | Fetch | Decode | Execute and commit | — |
| CFG-M4 | Fetch | Decode | Execute | Commit |

With registered response-valid, the bus returns to IDLE after ready and the Core consumes the pending status on the next edge. This preserves the zero-wait provisional totals of 4/5/6/7 cycles before synchronous fetch overhead. Each extra ACCESS wait adds one cycle. A same-edge handoff remains an independent experiment under DEC-005. PREADY held low indefinitely yields no finite completion latency.

| Waveform ID | Function / operation | Scenario | Signals shown | Figure |
|---|---|---|---|---|
| WF-001 | OP-01 | Reset and boot entry | Clock, reset, PC, request | [Review sketch](figures/WF-001.svg) |
| WF-002 | OP-02, OP-04 | Successful 1/2/3/4-cycle retirement | Request, instruction, stage, commit | [Review sketch](figures/WF-002.svg) |
| WF-003 | OP-03 | BIU macro fetch, address sample and Core capture | Clock, Core request, BIU ROM request, data valid, PSEL | [Review sketch](figures/WF-003.svg) |
| WF-004 | OP-03, OP-05 | Redirect discards old ROM response | Redirect, pending, response, PC | [Review sketch](figures/WF-004.svg) |
| WF-005 | OP-05 | Branch and JALR link | PC, target, result, commit | [Review sketch](figures/WF-005.svg) |
| WF-006 | OP-06 | APB read with and without wait | PSEL, PENABLE, PREADY, PRDATA, commit | [Review sketch](figures/WF-006.svg) |
| WF-007 | OP-07 | APB write with and without wait | PSEL, PENABLE, PREADY, PWDATA, PSTRB, PPROT | [Review sketch](figures/WF-007.svg) |
| WF-008 | OP-08 | APB wait, accepted error, sticky halt and reset recovery | PREADY, PSLVERR, BIU error response, o_fault, PC, retire, fetch request, reset | [Review sketch](figures/WF-008.svg) |
| WF-009 | OP-09 | IRQ in APB wait, admission after retire | Pending, PREADY, retire, trap CSR write, mepc | [Review sketch](figures/WF-009.svg) |
| WF-010 | OP-09 | Multiple edges while pending | IRQ edge, pending, take | [Review sketch](figures/WF-010.svg) |
| WF-011 | OP-10 | Reset coincident with PREADY and PSLVERR | Reset, select, enable, ready, error, fault, local retire | [Review sketch](figures/WF-011.svg) |
| WF-012 | OP-06, OP-07 | Consecutive APB instructions | APB phase, address, ready, commit count | [Review sketch](figures/WF-012.svg) |
| WF-013 | OP-02 | Combinational BIU ROM bypass | Request, matched word and external PSEL | [Review sketch](figures/WF-013.svg) |
| WF-014 | OP-09 | Higher IRQ preempts lower ISR, then two MRET returns | Trap entry, window, execution context, MRET | [Review sketch](figures/WF-014.svg) |
| WF-015 | OP-09 | Pending IRQ deferred at depth limit and admitted after unwind | Pending, depth limit, MRET and grant | [Review sketch](figures/WF-015.svg) |
| WF-016 | OP-11, OP-12 | Timer delay and optional local IRQ wake | Start, ticks, expiry and WFI | [Review sketch](figures/WF-016.svg) |
| WF-017 | OP-11, OP-12 | Polled timeout and cancellation | Local reads/write, expiry, timeout branch and external PSEL | [Review sketch](figures/WF-017.svg) |
| WF-018 | OP-11 | W=3 and DIV=1, high-bit masking and effective-zero cancel | Command word, counter, derived busy, sticky expiry | [Review sketch](figures/WF-018.svg) |
| WF-019 | OP-01, OP-02, OP-09 | BIU and combinational ROM: normal fetch, reset, taken IRQ and pending-only IRQ | Sampled reset, PC, request, word acceptance and redirect | [Timing diagram](figures/WF-019.svg) |
| WF-020 | OP-01, OP-02, OP-09 | Direct and combinational ROM: normal fetch, reset, taken IRQ and pending-only IRQ | Sampled reset, PC, request, word acceptance and redirect | [Timing diagram](figures/WF-020.svg) |
| WF-021 | OP-01, OP-03, OP-09 | BIU and synchronous macro: response coincides with reset or taken IRQ | Sampled request, raw response, reset, IRQ admission, discard, acceptance and replacement request | [Timing diagram](figures/WF-021.svg) |
| WF-022 | OP-01, OP-03, OP-09 | Direct and synchronous macro: response coincides with reset or taken IRQ | Sampled request, raw response, reset, IRQ admission, discard, acceptance and replacement request | [Timing diagram](figures/WF-022.svg) |

The user selected the expanded waveform set on 2026-12-13 and requested additional BIU fetch, nested IRQ and timer waveforms. WF-003 and WF-013 label the BIU build. The direct build uses the same edges with the top-level ROM adapter's request and response signals in place of the BIU instruction signals. The macro waveforms apply only to the multi-cycle schedules in §4.

The waveforms below show proposed edge relationships. They are design sketches rather than simulation traces. WF-008 shows APB error sampling on E6, Core fault entry on E7 with the registered response-valid handoff, and reset on E11. WF-011 shows reset taking priority over a coincident APB ready/error edge.

#### 10.3.1 Fetch routing and coincident response events

| `PARA_FETCH_VIA_BIU` | `PARA_ROM_SYNC` | Fetch state view | Timing example |
|---:|---:|---|---|
| 1 | 0 | Stateless qualification in the BIU adapter. Evaluate the combinational decision below for the BIU route. | WF-019 [viewer](figures/WF-019.html) · [WaveJSON](figures/WF-019.json) |
| 0 | 0 | Stateless qualification in the top-level adapter. Evaluate the same decision for the direct route. | WF-020 [viewer](figures/WF-020.html) · [WaveJSON](figures/WF-020.json) |
| 1 | 1 | One outstanding macro request in the BIU adapter. [FSM and guard mapping](figures/fsm/fsm_fetch_biu_macro.md) | WF-021 [viewer](figures/WF-021.html) · [WaveJSON](figures/WF-021.json) |
| 0 | 1 | The same macro response states in the top-level adapter. [FSM and guard mapping](figures/fsm/fsm_fetch_direct_macro.md) | WF-022 [viewer](figures/WF-022.html) · [WaveJSON](figures/WF-022.json) |

The combinational adapter adds zero fetch state bits. The Core's fetch boundary uses this decision on either route.

```mermaid
flowchart TD
    F[Core fetch boundary] --> R{Reset sampled active?}
    R -->|Yes| B[Suppress request and acceptance. Reload reset PC.]
    R -->|No| I{Interrupt taken or other redirect?}
    I -->|Yes| V[Suppress old-PC request and acceptance. Use redirect PC next.]
    I -->|No| Q{Qualified word and Core ready?}
    Q -->|Yes| A[Accept the word]
    Q -->|No| H[Wait at fetch boundary]
```

At the sampled rising edge, reset has highest priority. With reset released, a matched APB fault retains its Core priority over interrupt admission. A legally admitted interrupt (`w_irq_take`) redirects the Core at an instruction boundary before it accepts any word for the old PC. The Core then saves the next unexecuted PC to `mepc` and updates the machine trap state. A pending interrupt that fails admission (for example, with MIE clear) does not flush the fetch. A previously admitted instruction is never canceled by an arriving interrupt. `i_flush` is the adapter input for a Core redirect, including a taken interrupt.

For either route, adapter request acceptance and instruction acceptance are suppressed by active reset or `i_flush`. The synchronous adapter tracks at most one request. `w_macro_rsp` denotes arrival in its associated response slot. `w_inst_take` is the qualified Core handshake and requires released reset, no flush and a current, non-discarded word. The transition table in §10.1 and the two scoped macro figures use these conditions.

| Sampled condition at the old macro response edge | Adapter and Core action | Next eligible address |
|---|---|---|
| Reset active, with or without a simultaneous IRQ | Reset wins. Reject the arriving word, clear buffered validity and the request association, and suppress retirement and IRQ entry. | `PARA_RESET_VECTOR` after reset release |
| Reset released, IRQ taken at the fetch boundary | Consume the response slot as discarded. Do not load the instruction register or fill the optional buffer. Record trap state for the unexecuted PC. | Selected machine trap vector |
| Reset released, IRQ pending but not taken | The pending event alone does not invalidate the response. Accept the matched word if ready or keep it in the optional buffer. | Normal execution and subsequent PC selection |
| Reset released, earlier redirect marked the request for discard | Drain the late response. Do not accept or buffer it. | Redirect PC after the old slot drains |

When a redirect arrives before the macro word, hold the outstanding association with discard set until the scheduled response slot drains. In the illustrated fixed-latency profile a request sampled at E1 has its response slot at E2. If reset or a taken interrupt coincides with E2, the replacement request may be sampled at E3, subject to reset release, and its response at E4. A target macro with a response that can survive beyond that slot must specify a reset drain or cancellation contract under DEC-003 before it can be integrated. Old data must never be associated with a later request.

WF-019 through WF-022 show signal values sampled at the named edges. Macro data in a canceled response slot is shown as raw data with instruction acceptance low. The diagrams are per-route views of the same priority rules.

![WF-001 review waveform](figures/WF-001.svg)

~~~wavedrom
{"head":{"text":"Boot and reset"},"config":{"hscale":2},"signal":[{"name":"i_clk","wave":"p........"},{"name":"i_rst_n","wave":"0..1....."},{"name":"o_imem_req","wave":"0...1.0.."},{"name":"PC","wave":"x..=...=.","data":["Reset PC","Next PC"]},{"name":"Commit","wave":"0......10"}]}
~~~

![WF-002 review waveform](figures/WF-002.svg)

~~~wavedrom
{"head":{"text":"Non-memory retire opportunities from aligned admission"},"config":{"hscale":2},"signal":[{"name":"i_clk","wave":"p......."},{"name":"C1 commit","wave":"010....."},{"name":"C2 commit","wave":"0.10...."},{"name":"C3 commit","wave":"0..10..."},{"name":"C4 commit","wave":"0...10.."}]}
~~~

![WF-003 review waveform](figures/WF-003.svg)

~~~wavedrom
{
  "head": {
    "text": "BIU ROM lane: sampled macro request and Core acceptance"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p........."
    },
    {
      "name": "Core fetch request",
      "wave": "0.10......"
    },
    {
      "name": "BIU ROM request",
      "wave": "0.10......"
    },
    {
      "name": "ROM word address",
      "wave": "x.=x......",
      "data": [
        "PC A"
      ]
    },
    {
      "name": "Macro data valid",
      "wave": "0..10....."
    },
    {
      "name": "Core accepts BIU word",
      "wave": "0...10...."
    },
    {
      "name": "External APB PSEL",
      "wave": "0........."
    }
  ]
}
~~~

![WF-004 review waveform](figures/WF-004.svg)

~~~wavedrom
{"head":{"text":"Redirect abandons the old ROM response"},"config":{"hscale":2},"signal":[{"name":"i_clk","wave":"p........"},{"name":"Redirect","wave":"0..10...."},{"name":"Old response valid","wave":"0...10..."},{"name":"Accept old response","wave":"0........"},{"name":"New response valid","wave":"0......10"},{"name":"Accept new response","wave":"0.......1"}]}
~~~

![WF-005 review waveform](figures/WF-005.svg)

~~~wavedrom
{"head":{"text":"Branch and indirect jump commit"},"config":{"hscale":2},"signal":[{"name":"i_clk","wave":"p......."},{"name":"Decoded operation","wave":"x.=..=.x","data":["BEQ taken","JALR"]},{"name":"Commit","wave":"0..10.10"},{"name":"PC","wave":"=...=..=","data":["old","branch target","target"]},{"name":"Link write","wave":"0.....10"}]}
~~~

![WF-006 review waveform](figures/WF-006.svg)

~~~wavedrom
{"head":{"text":"APB read, zero wait followed by one inserted wait"},"config":{"hscale":2},"signal":[{"name":"i_clk","wave":"p.........."},{"name":"o_psel","wave":"0.1.0.1..0."},{"name":"o_penable","wave":"0..10..1.0."},{"name":"i_pready","wave":"0..10...10."},{"name":"i_prdata","wave":"x..=x...=x.","data":["data A","data B"]}]}
~~~

![WF-007 review waveform](figures/WF-007.svg)

~~~wavedrom
{"head":{"text":"APB write, zero wait followed by one inserted wait"},"config":{"hscale":2},"signal":[{"name":"i_clk","wave":"p.........."},{"name":"o_psel","wave":"0.1.0.1..0."},{"name":"o_penable","wave":"0..10..1.0."},{"name":"i_pready","wave":"0..10...10."},{"name":"o_pwdata","wave":"x.=.x.=..x.","data":["word A","word B"]},{"name":"o_pstrb","wave":"=.=.=.=..=.","data":["0","F","0","F","0"]}]}
~~~

![WF-008 review waveform](figures/WF-008.svg)

~~~wavedrom
{
  "head": {
    "text": "WF-008: APB error, precise CPU halt, reset recovery"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p............."
    },
    {
      "name": "i_rst_n",
      "wave": "1.........0.1."
    },
    {
      "name": "o_psel",
      "wave": "0.1...0......."
    },
    {
      "name": "o_penable",
      "wave": "0..1..0......."
    },
    {
      "name": "i_pready",
      "wave": "0....10......."
    },
    {
      "name": "i_pslverr",
      "wave": "x....1x......."
    },
    {
      "name": "BIU error response",
      "wave": "0.....10......"
    },
    {
      "name": "o_fault",
      "wave": "0......1...0.."
    },
    {
      "name": "PC",
      "wave": "=..........=..",
      "data": [
        "Faulting PC",
        "Reset PC"
      ]
    },
    {
      "name": "Normal retire / rd write",
      "wave": "0............."
    },
    {
      "name": "o_imem_req",
      "wave": "0...........1."
    }
  ],
  "foot": {
    "text": "Ready and PSLVERR sampled at E6. Core consumes BIU status at E7. Reset sampled at E11."
  }
}
~~~

![WF-009 review waveform](figures/WF-009.svg)

~~~wavedrom
{
  "head": {
    "text": "Pending IRQ waits for successful APB retirement"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p.........."
    },
    {
      "name": "APB ACCESS",
      "wave": "0..1..0...."
    },
    {
      "name": "APB ready",
      "wave": "0....10...."
    },
    {
      "name": "IRQ synchronized edge",
      "wave": "0...10....."
    },
    {
      "name": "IRQ pending",
      "wave": "0....1..0.."
    },
    {
      "name": "Normal retire",
      "wave": "0......10.."
    },
    {
      "name": "Trap CSR write",
      "wave": "0.......10."
    },
    {
      "name": "mepc",
      "wave": "x........=.",
      "data": [
        "next PC"
      ]
    }
  ]
}
~~~

![WF-010 review waveform](figures/WF-010.svg)

~~~wavedrom
{"head":{"text":"Additional edge while an interrupt is pending"},"config":{"hscale":2},"signal":[{"name":"i_clk","wave":"p.........."},{"name":"Synchronized IRQ edge","wave":"0.10.10...."},{"name":"Interrupt pending","wave":"0..1....0.."},{"name":"IRQ entry","wave":"0.......10."}]}
~~~

![WF-011 review waveform](figures/WF-011.svg)

~~~wavedrom
{
  "head": {
    "text": "WF-011: Reset wins over coincident PREADY and PSLVERR"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p........."
    },
    {
      "name": "i_rst_n",
      "wave": "1....0.1.."
    },
    {
      "name": "o_psel",
      "wave": "0.1...0..."
    },
    {
      "name": "o_penable",
      "wave": "0..1..0..."
    },
    {
      "name": "i_pready",
      "wave": "0....10..."
    },
    {
      "name": "i_pslverr",
      "wave": "x....1x..."
    },
    {
      "name": "o_fault",
      "wave": "0........."
    },
    {
      "name": "Local retire",
      "wave": "0........."
    },
    {
      "name": "Local ROM pending",
      "wave": "0........."
    }
  ],
  "foot": {
    "text": "Reset at the ready edge cancels local commit and fault entry. External side effects follow the endpoint reset contract."
  }
}
~~~

![WF-012 review waveform](figures/WF-012.svg)

~~~wavedrom
{"head":{"text":"Adjacent APB instructions have distinct handshake edges"},"config":{"hscale":2},"signal":[{"name":"i_clk","wave":"p.........."},{"name":"o_psel","wave":"0.1.0.1.0.."},{"name":"o_penable","wave":"0..10..10.."},{"name":"i_pready","wave":"0..10..10.."},{"name":"o_paddr","wave":"x.=.x.=.x..","data":["address A","address B"]},{"name":"Accepted completion","wave":"0..10..10.."}]}
~~~

![WF-013 review waveform](figures/WF-013.svg)

~~~wavedrom
{
  "head": {
    "text": "BIU combinational ROM lane bypass, no APB fetch"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p........."
    },
    {
      "name": "BIU ROM request",
      "wave": "0.10.10..."
    },
    {
      "name": "ROM word address",
      "wave": "x.=x.=x...",
      "data": [
        "A",
        "B"
      ]
    },
    {
      "name": "BIU instruction valid",
      "wave": "0.10.10..."
    },
    {
      "name": "Core consumes word",
      "wave": "0..10.10.."
    },
    {
      "name": "External APB PSEL",
      "wave": "0........."
    }
  ]
}
~~~

![WF-014 review waveform](figures/WF-014.svg)

~~~wavedrom
{
  "head": {
    "text": "Nested interrupts: save context, admit higher priority, MRET twice"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p..........."
    },
    {
      "name": "Trap entry",
      "wave": "0.10.10....."
    },
    {
      "name": "Firmware IRQ window",
      "wave": "0...1...0..."
    },
    {
      "name": "MRET",
      "wave": "0.......1010"
    },
    {
      "name": "PC context",
      "wave": "=.=..=..=.=.",
      "data": [
        "thread",
        "ISR low",
        "ISR high",
        "ISR low",
        "thread"
      ]
    },
    {
      "name": "Low IRQ blocked",
      "wave": "0.....1..0.."
    }
  ]
}
~~~

![WF-015 review waveform](figures/WF-015.svg)

~~~wavedrom
{
  "head": {
    "text": "IRQ pending when nesting budget exhausted; grant after unwind"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p........."
    },
    {
      "name": "Raw IRQ pending",
      "wave": "0..1....0."
    },
    {
      "name": "Depth limit",
      "wave": "0.1...0..."
    },
    {
      "name": "IRQ admitted",
      "wave": "0......10."
    },
    {
      "name": "MRET / unwind",
      "wave": "0....10..."
    }
  ]
}
~~~

![WF-016 review waveform](figures/WF-016.svg)

~~~wavedrom
{
  "head": {
    "text": "Timer delay: local start, ticks, expiry and wake"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p..........."
    },
    {
      "name": "Local start write",
      "wave": "0.10........"
    },
    {
      "name": "Timer active",
      "wave": "0..1....0..."
    },
    {
      "name": "Prescaled tick",
      "wave": "0....1010..."
    },
    {
      "name": "Sticky expired",
      "wave": "0.......1..."
    },
    {
      "name": "Core WFI parked",
      "wave": "0...1....0.."
    },
    {
      "name": "Timer local pending",
      "wave": "0.......1..."
    }
  ]
}
~~~

![WF-017 review waveform](figures/WF-017.svg)

~~~wavedrom
{
  "head": {
    "text": "Timer timeout polling; cancel clears expiry without external APB"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p..........."
    },
    {
      "name": "Local start write",
      "wave": "0.10........"
    },
    {
      "name": "Local timer reads",
      "wave": "0...101010.."
    },
    {
      "name": "Sticky expired",
      "wave": "0......1..0."
    },
    {
      "name": "Firmware timeout branch",
      "wave": "0........10."
    },
    {
      "name": "Local cancel write",
      "wave": "0........10."
    },
    {
      "name": "External APB PSEL",
      "wave": "0..........."
    }
  ]
}
~~~

![WF-018 review waveform](figures/WF-018.svg)

~~~wavedrom
{
  "head": {
    "text": "WF-018: W=3, divider bypass and high-bit command masking"
  },
  "config": {
    "hscale": 2
  },
  "signal": [
    {
      "name": "i_clk",
      "wave": "p.........."
    },
    {
      "name": "Local timer write",
      "wave": "0.10..10..."
    },
    {
      "name": "Command word",
      "wave": "x.=x..=x...",
      "data": [
        "0xB",
        "0x8"
      ]
    },
    {
      "name": "Counter value",
      "wave": "=..====....",
      "data": [
        "0",
        "3",
        "2",
        "1",
        "0"
      ]
    },
    {
      "name": "Busy (count nonzero)",
      "wave": "0..1..0...."
    },
    {
      "name": "Sticky expired",
      "wave": "0.....10..."
    }
  ],
  "foot": {
    "text": "Only bits 2:0 load. 0xB counts 3 ticks. 0x8 masks to zero and cancels."
  }
}
~~~

### 10.4 Arbitration, buffering, and throughput

One instruction occupies the core and one APB command owns the bus. A second instruction cannot commit while the current APB operation waits. Compare actual throughput using cycles multiplied by measured clock period and include I/O stalls.

### 10.5 Memories and storage

Proposed vendor-neutral model contract. The wrapper supplies clock, enable and word index to the macro. An asserted enable at $E_1$ captures the address. Data and logical response validity appear after that edge. The core associates data at $E_2$. Reset clears adapter validity rather than macro contents. The functional model reads an immutable production-format image, checks address alignment/range, and tests disabled outputs and missing words. Macro array depth, pin polarities, access delay, disabled-output behavior and initialization policy must be reconciled with the selected compiler deliverables.

Physical integration needs the vendor functional Verilog view, matching Liberty timing/power at production process/voltage/temperature corners, LEF physical abstraction, layout view, and any required verification/test collateral. Establish address/enable setup and hold, clock-to-data, output loads and clock requirements using those views. A behavioral model represents timing in clock cycles. It does not establish a physical ROM implementation or 800 MHz closure.

## 11. Register and programming model

### 11.1 CSR specification source

The draft CPU-local MMIO register contract is [MRV_CPU_CSR.xlsx](MRV_CPU_CSR.xlsx), sourced from [mrv_cpu_regs.json](mrv_cpu_regs.json). It provides timer command/status, IRQ admission window and map version. These registers are reached by normal aligned LW/SW through the BIU local decode. External SoC devices still own their own register maps. The RISC-V machine CSRs are a separate architectural address space reached by CSRRW, CSRRS and CSRRC, not duplicate MMIO registers. The minimal privileged contract uses mstatus, mie, mip, mtvec, mscratch, mepc, mcause and mtval. Decode legal CSR addresses and privilege/access conditions, and trap unsupported CSR accesses. Do not advertise unimplemented extensions through misa.

### 11.2 Software sequences

M means mandatory for the selected path. O means conditional.

~~~mermaid
flowchart TD
  U01["U01 [M] Select schedule and ROM"] --> U02["U02 [M] Bind image"]
  U02 --> U03["U03 [M] Establish clock and reset"]
  U03 --> U04["U04 [M] Run and observe completion"]
~~~

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| U01 | Select profile | M | Elaboration | N/A (static parameters) | Choose legal timing, ROM and register modes. |
| U02 | Bind image | M | ROM and linker map | N/A (image) | Place reset and interrupt code at mapped vectors. |
| U03 | Release reset | M | Clock/reset pins | N/A (pins) | Enter from the reset vector under a stable clock. |
| U04 | Execute operation | M | ROM and APB4 | N/A (external map) | Run commands and look for platform-defined completion. |

#### 11.2.1 Initialization

Applies to every configuration. The integrator binds the image and establishes the clock, reset and always-on completion path before release.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| IN01 | Check image and vectors | M | ROM generation | N/A (image) | Avoid executing unmapped or wrong boot words. |
| IN02 | Sample reset and release | M | CLK-CORE reset | N/A (reset) | Clear CPU pending state and begin at the boot entry. |

#### 11.2.2 Interrupt service

The selected vector uses the platform cause and standard mtvec behavior. Firmware owns the context stack and acknowledges the source within the appropriate platform protocol. Keep MIE disabled until the handler's machine CSR context and GPRs are safe and the local IRQ window is programmed.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| IR01 | Capture trap context | M | Machine trap and CSRRS reads | mepc, mcause, mstatus and any changed mie | Save return PC/status and clobbered registers into an always-on stack frame. |
| IR02 | Publish nesting window | M | Local SW | mrv_irq_window.prio/depth | Raise the priority floor and record handler depth after the frame exists. |
| IR03 | Allow preemption | O | CSRRS | mstatus.MIE | Enable only if the ISR is preemptible and the configured window has space. |
| IR04 | Service and acknowledge | M | Platform APB map or timer local write | Peripheral source or mrv_tmr_cmd.ticks | Clear the real source. |
| IR05 | Disable and restore | M | CSRRC and local SW plus stack loads | mstatus.MIE, mrv_irq_window, saved machine CSRs | Stop new admission while restoring the interrupted context. |
| IR06 | Return | M | MRET | mepc and mstatus | Restore machine interrupt state under RISC-V rules and resume the saved PC. |

#### 11.2.3 Direct Memory Access

Direct Memory Access (DMA) is absent from the proposed scope. Firmware uses CPU-initiated APB word accesses.

#### 11.2.4 Single-cycle execution

Requires combinational ROM on the selected fetch route per DEC-001.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| S01 | Select single-cycle and run | M | Elaboration and ROM | N/A (static) | Execute a non-memory operation in one base cycle. |

#### 11.2.5 Two-cycle execution

Applies to CFG-M2. ROM latency and peripheral waits can extend total execution.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M201 | Select two cycles and run | M | Elaboration and ROM | N/A (static) | Exercise the merged fetch/decode and execute/commit stages. |

#### 11.2.6 Three-cycle execution

Applies to CFG-M3 with separate fetch and decode.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M301 | Select three cycles and run | M | Elaboration and ROM | N/A (static) | Separate ROM and decode timing. |

#### 11.2.7 Four-cycle execution

Applies to CFG-M4 and preserves the baseline multi-cycle default.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M401 | Select four cycles and run | M | Elaboration and ROM | N/A (static) | Separate execute and architectural commit. |

#### 11.2.8 APB power control

The platform supplies its approved always-on peripheral map and a response path. Read-modify-write is reserved for peripherals that explicitly support it.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| P01 | Issue approved access | M | CPU load/store and APB4 | N/A (external target map) | Send the clock, reset or power command. |
| P02 | Verify outcome | M | APB completion and platform acknowledgement | N/A (external status map) | Wait for the dependency before executing the next command. |
| P03 | Recover by reset | O | Observe o_fault and assert i_rst_n low across a rising edge | N/A (hardware fault output and reset input) | Applies after an accepted APB error. The firmware restarts at the reset vector when reset is released. |

### 11.3 CSR connection to the design

The local BIU interface delivers timer and window reads/writes without occupying the external APB FSM. Timer status derives from local registered state. A qualified timer command write is consumed once even if the instruction stalls; if the register implementation holds a write-only value, clear that request after consumption. Version fields in the implementation map use library tie cells through m_vlsit_tie. The workbook describes the proposed register structure; adapter and generator sign-off are tracked under DEC-010.

### 11.4 APB access behavior of the CSR

The CPU sees the private timer and interrupt window through the BIU local path. These accesses never assert external PSEL. An unmapped local address or unsupported local access uses the synchronous local access-fault path. External APB PSLVERR retains the separate, reset-only o_fault policy in Section 12.

### 11.5 Timer delay and timeout

A write to mrv_tmr_cmd.ticks starts or cancels the one-shot. The write data is masked to its low W bits, where W = PARA_TIMER_W. A nonzero effective count loads the W-bit counter, resets the divider phase, clears old expiry and produces the first tick after PARA_TIMER_DIV active clock periods. An effective zero cancels and clears expiry, including a command with only out-of-range high bits set. The command register stays 32 bits for every legal build. Each tick decrements while active. The last tick clears busy, sets sticky expiry and can assert the optional local timer interrupt. Reset wins over commands and ticks, and a committed command wins over a concurrent tick. No timer state enum or separate busy flop is required. Busy is count != 0, and expired is a sticky bit set on a qualified 1-to-0 tick. A disarmed timer holds count at zero. The divider uses the minimum width needed to count to PARA_TIMER_DIV minus one; DIV=1 bypasses divider storage and ticks on every enabled clock. The loaded duration is $N\times\mathrm{DIV}/f_{clk}$, with N from 1 through $2^W-1$. At 800 MHz and DIV=800 the default W=20 covers 1 us to 1.048575 s; W=32 extends the same resolution to 4,294.967295 s. The timer clock stays active while the Core parks, enters an ISR or waits on APB. The smallest profile reserves timer programming for the owning context by firmware policy.

Poll mrv_tmr_stat.expired via LW, BEXTI and branch for a software timeout. A timer-enabled wait may park in WFI then recheck expiry after wake. Expiry does not abort an APB transfer that does not complete. The bridge or platform owns bounded transfer recovery.

## 12. Error handling and recovery

| Condition | Local action | System consequence |
|---|---|---|
| PREADY remains low | Hold command and defer interrupt/commit | Platform must return completion or reset the affected protocol domain under an approved policy |
| PSLVERR at completion | Finish the APB transaction and deliver one matched error response. Retain the faulting PC, suppress normal retirement/writeback, assert o_fault and halt until reset. | A write might already have changed external peripheral state. The platform must not assume rollback. |
| Synchronous ROM response loses association | Discard response | Request using the correct new PC |
| Unmapped or misaligned ROM access | No aliasing or automatic rounding of PC | Report or deliver the selected platform-specific response |
| Reset and ready coincide | Reset wins over local architectural commit | Endpoint may still sample the transfer unless coordinated reset excludes it |

The BIU samples PSLVERR on the rising edge that completes a selected ACCESS with PREADY high. After the bus returns to IDLE, the registered response-valid bit qualifies the matched error status. The Core enters FAULT and asserts o_fault after the edge that consumes this status. The same rule applies to single-cycle and all multi-cycle schedules. If a direct handoff is later approved under DEC-005, the status-consumption edge coincides with the APB completion edge.

While halted, the CPU holds the faulting instruction address and issues no instruction fetches or APB requests. It takes no interrupts and does not update architectural registers. A rising edge with i_rst_n low clears o_fault, invalidates pending state and reloads PARA_RESET_VECTOR. Reset release makes the first boot fetch eligible.

## 13. Performance, power, and area

### 13.1 Frequency and combinational logic depth targets

| Target ID | Clock domain | Frequency (period) | Hard / goal | Usable logic time per stage | Maximum combinational depth per register-to-register stage | Input and output logic budget | Technology basis | Source |
|---|---|---|---|---|---|---|---|---|
| FREQ-001 | CLK-CORE | 800 MHz (1.25 ns) | Product target | Period minus edge, setup, uncertainty and routing terms | 27/25 mapped levels single-cycle (32/16 registers); 20 levels multi-cycle | Open until the macro and bridge budgets are available | Yosys/ABC generic depth; independent of target-library STA | User, 2026-12-13 |

Baseline levels are 54/51 for single-cycle and 32/32 for multi-cycle (32/16 registers). Use the same Yosys/slang, `abc -g simple` and `ltp -noff` comparison with bit-immediate operations enabled. Generic logic depth and Static Timing Analysis (STA) are distinct deliverables. Compute setup and hold against the requested 1.25 ns clock and characterized implementation. Macro clock-to-data, input setup, clock uncertainty and wire delay consume this period. The area and power limits are open.



| Resource comparison, bit-immediate enabled and 16 registers | Checked-in baseline | Maximum cells for at least 30% reduction |
|---|---:|---:|
| Single-cycle | 3,700 | 2,590 |
| Multi-cycle against four-cycle baseline | 3,806 | 2,664 |

Use matching flattened Yosys/ABC settings. Count the entire CPU boundary, including the elaborated fetch path, BIU data lane, timer, IRQ window and required context storage. Report the scratch/stack storage and ROM macro separately when external, with any design-specific bridge resources included in the system comparison. Measure each offered schedule for both fetch routes. Reuse arithmetic and narrow register selection where timing and ISA semantics permit; compare a one-read-port register file only in schedules that retain their published cycles. The area thresholds and 800 MHz are acceptance criteria, not measured results for the proposed RTL.

### 13.2 Deep combinational paths and architecture decisions

| Path ID | Block / function | Start → end | Estimated depth | Target | Decision | Latency or interface impact | Requirement |
|---|---|---|---|---|---|---|---|
| DP-001 | Decode and PC select | Instruction input → PC | 54/51 levels measured | FREQ-001 | Parallel branch comparison and separate PC-relative adder | None intended | REQ-PERF-001 |
| DP-002 | JALR | Register file → PC | Pending path synthesis | FREQ-001 | Fast operand read and target alignment | None intended | REQ-PERF-001 |
| DP-003 | ALU/writeback | Register file → register file | Pending path synthesis | FREQ-001 | Compare grouped read mux, carry and result selection | Mode dependent | REQ-PERF-001 |
| DP-004 | Link value | PC → destination register | 32 levels measured in baseline multi-cycle | FREQ-001 | Precompute and capture link earlier | Within selected execution schedule | REQ-PERF-001 |
| DP-005 | ROM read | Address/enable → macro data → capture | Macro Liberty arcs pending | FREQ-001 | Isolate macro fetch timing from retirement | Synchronous fetch interval per DEC-001 | REQ-PERF-002 |
| DP-006 | APB response | ready/data/error → local commit | Pending constrained STA | FREQ-001 | Use a response-valid bit with APB IDLE; retain registered capture unless direct completion is timing-clean | Optional APB handoff cycle | REQ-PERF-002 |
| DP-007 | Nested IRQ | Pending/window → priority encoder and vector PC | Pending synthesis | FREQ-001 | Filter priorities before vector selection; compare bounded priority tree versus registered decision | Report interrupt entry separately | REQ-INT-002 |
| DP-008 | Timer | Prescaler/counter → expiry | Pending synthesis | FREQ-001 | Separate prescaler and countdown update; use registered expiry for IRQ | One timer tick resolution | REQ-TMR-001 |

Report each configuration, even if it fails. Among passing configurations choose the fewest cycles that meets the frequency required for the product.

### 13.3 Overall area and timing optimization order

| Priority | Change to evaluate | Acceptance and risk |
|---|---|---|
| 1 | Elaborate only one execution schedule and one ROM capture path. Share decode, writeback and commit across legal profiles; carry only payload fields live across each selected edge. Reset validity rather than every data bit where reset semantics allow. | Check equivalence by retired instruction and APB command. Do not expose stale payload after reset or redirect. |
| 2 | Keep APB command storage single-owner, encode three phases and make the response handoff a valid bit. Consider making the two defined phase bits direct registered PSEL/PENABLE representations. Avoid a redundant output state register when protocol timing remains clean. | Worst-case wait/error/reset and no second issue while response-valid. Compare state encoding and cell area after mapping. |
| 3 | Use grouped register-file reads and a shared PC/address arithmetic path where time permits. Measure a single-read-port candidate only for schedules that meet their promised cycle counts. Preserve two simultaneous source values where the ISA and profile require them. | Single-cycle remains one base cycle. Reject a sharing mux that worsens worst feasible timing. |
| 4 | Width-size timer and divider at elaboration, derive terminal/busy from count and gate state changes by clock enable. For the wider counter, evaluate grouped decrement/terminal reduction if that path becomes critical. Decode IRQ priority and depth from bounded fields instead of runtime priority registers per source. | Measure W=1/20/32 and DIV=1/800. Register expiry before interrupt arbitration. Do not create an extra clock domain or infer a combinational clock gate. |
| 5 | Use demand fetch with a bypass and at most one optional word buffer. Compare buffer elimination or cold-boot priming only with actual ROM timing. | Preserve stale-response discard and count ROM/BIU logic within the same measured boundary. |

Compare variants under identical constraints and report actual state bits, sequential cells, total mapped cells, longest path, hold/clock constraints, APB/ROM cycles and firmware footprint. Evaluate one change at a time before combining results. The two-controller target is a structural optimization, not a substitute for the **800 MHz and ≥30% resource reduction** acceptance criteria.

### 13.4 Instruction fetch configurations

Cycles are specified from the first eligible request interval. **Fetch** ends at matched word acceptance. **S1/M2/M3/M4** counts end at retirement of a non-memory instruction. The reference case has one request in flight, a ready Core, no prefetch or extra buffering delay, and no reset, redirect, interrupt or APB stall. The two route choices use the same ROM address checks, request qualification and architectural semantics.

| Fetch route and ROM | Parameters `FETCH_VIA_BIU / ROM_SYNC` (both prefixed `PARA_`) | Fetch cycles | Retirement cycles S1/M2/M3/M4 | Candidate critical fetch path | Expected resources relative to the other route with the same ROM | 800 MHz disposition |
|---|---|---:|---|---|---|---|
| BIU, combinational | 1 / 0 | 1 | 1 / 2 / 3 / 4 | PC register → BIU-local adapter address decode and word select → ROM → qualification → Core stage endpoint | One BIU-local adapter and one combinational ROM. No macro response tracking. Dedicated fetch wires; no APB arbitration or route-specific register. | Evaluate M3/M4 if the ROM access and stage setup fit in the 1.25 ns clock budget. M2 also includes decode in that stage. S1 has the highest timing risk. |
| Direct, combinational | 0 / 0 | 1 | 1 / 2 / 3 / 4 | PC register → top-level adapter address decode and word select → ROM → qualification → Core stage endpoint | Same adapter functions and ROM image. BIU instruction lane and interconnect are omitted. Equivalent logic may flatten to the same cell count. | Fastest latency candidate with M3 if it closes timing. Evaluate M4 if a downstream execution path limits M3. Both still need the full combinational ROM access in the fetch stage. |
| BIU, synchronous macro | 1 / 1 | 2 | Illegal / 3 / 4 / 5 | Interval 1: PC register → BIU-local adapter → macro address/enable setup. Interval 2: macro clock-to-data → matched-response qualification → Core stage endpoint. | One macro and one BIU-local adapter with pending/discard tracking. An optional buffer adds one 32-bit word and its valid bit if retained. | Viable M3/M4 candidate if both macro paths, macro cycle time and all Core stages pass. Evaluate against the direct macro build after mapping and placement. |
| Direct, synchronous macro | 0 / 1 | 2 | Illegal / 3 / 4 / 5 | Interval 1: PC register → top-level adapter → macro address/enable setup. Interval 2: macro clock-to-data → matched-response qualification → Core stage endpoint. | Same macro and response handling as the BIU variant. BIU instruction lane and interconnect are omitted. No runtime source mux in either build. | First production timing candidate with M4. Qualify M3 next for one fewer retirement cycle and M2 only if its combined fetch/decode and execute/commit stages both close. |

The Core stage endpoint is architectural writeback or next-PC commit in S1, the fetch/decode boundary in M2, and the fetch capture in M3/M4. Decode, execute, interrupt selection and APB response handling can set the overall critical path even when fetch passes. CFG-S1 with a synchronous macro is illegal on both fetch routes per DEC-001.

At **800 MHz**, each setup path must meet the **1.25 ns** period with the applicable clock-to-output, combinational and wire delays, setup time and clock uncertainty. Check setup and hold at the required process, voltage and temperature corners. For the synchronous macro, also check the library minimum cycle time and clock pulse widths. Moving the same adapter out of the BIU may affect placement and routing. Timing priority for the direct macro build is an evaluation choice, with no measured route advantage assumed.

The [overall specification](../MRV-CPU-OVERALL-SPEC.md#measured-generic-size-and-depth) records generic cell counts and logic depth for all 14 legal optimized builds. The two routes give equal results for each matching schedule and ROM timing. S1 uses 5,295 cells and 30 levels, down from 5,412 cells and 53 levels in v3. The [M2 rerun](../M2-SYNTHESIS-REPORT.md) measured 4,895 cells at 29 levels with combinational ROM and 4,899 cells at 28 levels with macro timing. M3 uses 4,978–4,979 cells and 25 levels, and M4 uses 5,141–5,144 cells and 21 levels. M2 gives the fewest multi-cycle instruction cycles. M4 gives the shallowest measured path, one level above the 20-level limit. The generic measurements exclude ROM storage. The 25-level S1 target and the accepted 16-register CPU cell ceilings of **2,590** for S1 and **2,664** for multi-cycle remain unmet.

For production, report the worst fetch and overall path endpoints, delay in ns, setup and hold slack, library-mapped CPU cell area and ROM area for each evaluated build. Hold the firmware, ROM depth, schedule, timer and IRQ parameters, ROM model and constraints fixed across a route pair. Include the ROM area in the implementation total. Among builds that meet the timing and area targets, select the lowest cycle count for the production firmware workload.

## 14. RTL implementation contract

### 14.1 Required coding baseline

Use VLSIT v2 with static elaboration choices, one shared datapath, and explicit in-flight validity. Keep vendor ROM semantics in an adapter. Synthesis file lists shall select the physical wrapper/black box. Simulation selects the corresponding functional model.

### 14.2 RTL hierarchy

The production filelist has three SystemVerilog sources with one design module in each.

| Source | Module | Ownership |
|---|---|---|
| `configurable_cpu/rtl/m_vlsit_mrv_cpu.sv` | `m_vlsit_mrv_cpu` | One CPU, the elaborated instruction route, APB4 requester and local timer |
| `configurable_cpu/rtl/csr/m_vlsit_csr_mrv_cpu.sv` | `m_vlsit_csr_mrv_cpu` | Generated CSR with same-clock access |
| `configurable_cpu/rtl/m_vlsit_tie.sv` | `m_vlsit_tie` | CSR version and protection-control constants |

```mermaid
flowchart LR
    subgraph top[m_vlsit_mrv_cpu]
      C[Scheduler and one datapath] <--> F[Selected ROM route]
      C <--> B[APB4 requester and local decode]
      B <--> T[Timer]
    end
    F <-->|Instruction words| R[On-chip ROM interface]
    B <-->|Private local bus| S[m_vlsit_csr_mrv_cpu]
    V[m_vlsit_tie] --> S
    B <-->|Data transactions| A[APB4 pins]
```

The functional diagrams and child specifications describe logic that was merged into the top. They identify algorithm and interface responsibilities within the module.

| Functional boundary | Logical count | Function | HDS classification | Functional description |
|---|---:|---|---|---|
| `m_vlsit_mrv_cpu` | 1 | Structural top | top | This document |
| `m_vlsit_mrv_cpu_core` | 1 | Scheduler, PC and commit | logical | [M01 specification and diagram](modules/M01_m_vlsit_mrv_cpu_core.md) |
| `m_vlsit_mrv_cpu_imem` | 1 | ROM latency and association, instantiated in the BIU or at the top | logical | [M02 specification and diagram](modules/M02_m_vlsit_mrv_cpu_imem.md) |
| `m_vlsit_mrv_cpu_ctrl` | 1 | Decode/control | logical | [M03 specification and diagram](modules/M03_m_vlsit_mrv_cpu_ctrl.md) |
| `m_vlsit_mrv_cpu_alu` | 1 | Shared ALU | logical | [M04 specification and diagram](modules/M04_m_vlsit_mrv_cpu_alu.md) |
| `m_vlsit_mrv_cpu_regfile` | 1 | Register storage/read paths | logical | [M05 specification and diagram](modules/M05_m_vlsit_mrv_cpu_regfile.md) |
| `m_vlsit_mrv_cpu_biu` | 1 | APB4 Requester, internal timer/IRQ-window decode and optional instruction lane | logical | [M06 specification and diagram](modules/M06_m_vlsit_mrv_cpu_biu.md) |
| `m_vlsit_mrv_cpu_immgen` | 1 | Immediate generation | logical | [Baseline specification](../MRV-CPU-SPEC.md) |
| `m_vlsit_mrv_cpu_brcomp` | 1 | Compare operands | logical | [Baseline specification](../MRV-CPU-SPEC.md) |

Internal operand storage is schedule dependent. S1 reads two operands together. The multi-cycle profiles read rs1 in the decode interval and reuse that port in Execute for rs2. The branch comparator or store data selector sees the second operand while the address ALU uses the saved first operand. The cycle partition in §4 remains the reference.

### 14.3 Synthesis assumptions

Use one CPU per instance. Unselected scheduling paths shall elaborate away. ROM synthesis and STA require the corresponding technology macro collateral. The standalone simulation ROM is an off-core artifact.

## 15. Verification specification

### 15.1 Scope and strategy

Compare ordered retirement traces and APB effects across all legal schedule, fetch route and ROM timing combinations. Inject interrupts at the same architectural milestone for equivalence rather than the same absolute cycle.

### 15.2 Requirement-based test plan

| Test | Acceptance |
|---|---|
| TEST-ELAB-01 | Elaborate the 14 legal schedule, route and ROM combinations in §4. Verify that CFG-S1 with a synchronous macro fails for both fetch routes and that unsupported active multi-cycle counts fail. |
| TEST-LAT-01 | Exact cycles with no stalls, incremental wait cycles, and the same ordered architectural/APB effects. |
| TEST-EQ-01 | Exact cycles with no stalls, incremental wait cycles, and the same ordered architectural/APB effects. |
| TEST-ROM-01 | For both routes, check reset-vector fetch, sequential execution, redirects, handler entry and MRET. Compare mapped words and fetch cycles for the same ROM timing profile. Inspect connectivity for one ROM adapter and no instruction traffic on APB. Check that reset and redirects discard stale responses. |
| TEST-ROM-02 | On both macro routes, drive reset and a taken interrupt separately at the response edge. Check that reset overrides concurrent IRQ eligibility, that neither collision accepts or buffers the old word, and that the first replacement request uses the reset or trap vector. Repeat with a pending-only IRQ, an earlier redirect and Core backpressure. Check one outstanding request and compare sampled edges with WF-021 and WF-022. |
| TEST-APB-01 | Stable fields, correct attributes and exactly one completion. Verify ACCESS returns to IDLE on ready, pending response blocks new command admission, and reset discards the response without writeback. |
| TEST-APB-02 | Stable fields, correct attributes and exactly one completion. Verify ACCESS returns to IDLE on ready, pending response blocks new command admission, and reset discards the response without writeback. |
| TEST-APB-03 | Verify one completion per failing access, hold of the faulting PC, absent retirement/writeback, sticky o_fault, no IRQ entry or new requests, and restart only by reset. Check that PSLVERR outside a qualified completion is ignored. |
| TEST-IRQ-01 | Check per-source pending, machine trap CSRs and direct/vectored entry at boundary, including IRQ after an APB wait. |
| TEST-IRQ-02 | Check preemption, context save/restore, priority tie, depth limit and deferred grant after unwind. |
| TEST-TMR-01 | Sweep W=1/20/32 and DIV=1/800. Check exact ticks, maximum count, the W=3 masking example in WF-018, effective-zero cancel, command/expiry/reset collisions, WFI wake without external APB traffic, and timeout polling. |
| TEST-RST-01 | Verify reset priority over coincident PREADY/PSLVERR, no local commit or fault entry on that edge, clearing o_fault and restarting at the reset vector. |
| TEST-ISA-01 | Check all 16 exact encodings, rejected instructions/upper registers, CSRRW/RS/RC, WFI and MRET semantics, and JALR alignment without link write on trap. |
| TEST-SYN-01 | Compare legal schedule, fetch route and ROM timing combinations as defined in §13.4. Report cell counts against the 2,590/2,664 limits, ROM area, deepest path and reset/timer/IRQ overhead. |
| TEST-STA-01 | Report fetch and overall paths, setup and hold results, applicable macro clock checks and a pass/fail decision at 800 MHz for each legal configuration. |

### 15.3 Assertions and coverage

Assert at most one admitted instruction, one architectural commit, no duplicate APB completion per instruction, no unqualified macro response consumption, valid x0 and stable APB command. Cover selected profiles, reset and error coincidences, variable waits and interrupt phases.

### 15.4 Formal, CDC, and RDC

Model fairness only for requirements that need eventual completion. Prove safety properties with unbounded waits permitted. Check the interrupt synchronizer structurally and review platform reset integration.

## 16. DFT and testability

Design for Test (DFT), scan and production ROM test methodology follow the SoC requirements and macro supplier. Test access, retention, and additional pins require approval in the integration contract.

## 17. Physical design and timing integration

### 17.1 Timing constraints and budgets

#### 17.1.1 Clock and analysis scenarios

Constrain the normal functional clock to 1.25 ns. Specify both setup and hold corners and actual clock uncertainty. Record configuration, cell library and load assumptions together.

#### 17.1.2 Interface timing budgets

Constrain ROM address/enable to the macro sample edge and macro data to core capture. Constrain APB outputs and ready/data/error inputs with real SoC delays. Confirm that macro and bridge remain timing-valid during platform transitions.

#### 17.1.3 Timing exception inventory

Only the asynchronous interrupt entry into the first synchronizer stage is a candidate exception. Time the remaining synchronizer chain. Instruction cycle count alone does not justify a multicycle constraint.

### 17.2 Physical assumptions

Keep required components in the always-on region. Use a characterized macro and document its boundary placement and pin mapping. The 800 MHz target does not imply that the current baseline or provisional schedules meet timing.

## 18. Security, safety, and reliability

Peripheral interlocks belong to the SoC. The firmware uses the approved clock/reset/power command sequence and a valid acknowledgement path. The CPU profile has no privilege isolation claims, integrity checker or certified safety integrity level. Full-word read-modify-write is permitted only where the peripheral defines it.

## 19. Requirement-to-verification traceability

| Requirement | Sections | Evidence | Status |
|---|---|---|---|
| REQ-PARAM-001 | 4, 8 | TEST-ELAB-01 | Specified; verification planned |
| REQ-FUNC-001 | 5, 10 | TEST-EQ-01 | Proposed |
| REQ-ROM-001 | 1, 6, 10 | TEST-ROM-01 | Specified; verification planned |
| REQ-ROM-002 | 6, 10 | TEST-ROM-02 | Proposed |
| REQ-APB-001 | 6, 10 | TEST-APB-01 | Proposed |
| REQ-APB-002 | 6, 10 | TEST-APB-02 | Proposed |
| REQ-APB-003 | 6, 12 | TEST-APB-03 | Specified; verification planned |
| REQ-FAULT-001 | 6, 10, 12 | TEST-APB-03, TEST-RST-01 | Specified; verification planned |
| REQ-INT-001 | 6, 10 | TEST-IRQ-01 | Planned regression |
| REQ-RESET-001 | 7, 10 | TEST-RST-01 | Planned regression |
| REQ-ISA-001 | 8, 9 | TEST-ISA-01 | Planned regression |
| REQ-PERF-001 | 13 | TEST-SYN-01 | Target |
| REQ-PERF-002 | 13, 17 | TEST-STA-01 | Target |
| REQ-VER-001 | 15 | TEST-LAT-01, TEST-EQ-01 | Planned |
| REQ-FETCH-001 | 4, 5, 6, 8, 10, 14 | TEST-ROM-01, TEST-ROM-02 | Specified; verification planned |
| REQ-INT-002 | 6, 8, 10, 11 | TEST-IRQ-02 | Planned |
| REQ-TMR-001 | 8, 10, 11 | TEST-TMR-01 | Planned |
| REQ-PERF-003 | 13 | TEST-SYN-01 | Target |

## 20. Assumptions, dependencies, and decisions

| ID | State | Decision | Impact |
|---|---|---|---|
| DEC-001 | Confirmed, 2026-12-13 | CFG-S1 supports combinational ROM only. Synchronous ROM macro is legal only with CFG-M2, CFG-M3 or CFG-M4. The same matrix applies to BIU and direct fetch. | Reject CFG-S1 with a synchronous macro at elaboration. The macro demand fetch adds one cycle to the selected multi-cycle schedule. |
| DEC-002 | Confirmed, 2026-12-13 | APB4 error halts the CPU at the faulting instruction and asserts o_fault. Only synchronous reset clears the halt. | Required for every processor timing profile. |
| DEC-008 | Open | Approve SoC APB protection attribute constants. | Independent of the confirmed fault-halt policy. |
| DEC-003 | Open | Select PDK, ROM macro, depth, map, inactive output behavior, invalid address handling, realistic PVT and I/O budgets. | Required for physical model and 800 MHz timing. |
| DEC-004 | Proposed | Confirm final structural hierarchy and port ownership before releasing the child drafts and FSM sources. The illustrated state identifiers remain proposed. | Determines final module and figure inventory. |
| DEC-005 | Proposed | Encode only APB IDLE, SETUP and ACCESS. Keep the response in a registered valid/data/error handoff while bus phase is IDLE. Evaluate same-edge handoff separately. | Baseline handoff cycle count is preserved. Any direct-handoff change requires timing and protocol evidence. |
| DEC-006 | Open | Confirm interrupt sampling envelope, DFT and external reset/recovery ownership. | Required for complete physical integration. |
| DEC-007 | Confirmed | APB4, dual ROM profiles, 800 MHz, existing VLSIT v2 names, Markdown under docs and expanded waveform plan. | Draft scope fixed by user 2026-12-13. |
| DEC-009 | Confirmed, 2026-12-13 | 16 standard encodings, BIU-local ROM lane, configurable nested IRQ, internal timer, 800 MHz and at least 30% fewer cells. | No RTL change in this revision. |
| DEC-010 | Open | Confirm local MMIO aperture, CPU register-map version, applicable generation/adapter flow, handler stack memory and platform input timing. | Sign-off dependency; the workbook and timer/IRQ settings are draft proposals. |
| DEC-011 | Specified, 2026-12-13 | Timer width 1–32, default 20; keep timer/IRQ/ROM logical views without separate encoded controllers, and use the three-phase BIU. | Area and frequency effects require synthesis and STA. |
| DEC-012 | Confirmed, 2026-12-13 | Production MRV-CPU executes exclusively from on-chip ROM. Combinational ROM and synchronous ROM macro are elaboration-time implementation profiles. The boot-source strap, RAM execution and external QSPI Flash recovery are out of scope. | A production ROM image has no field code update path. |
| DEC-013 | Confirmed, 2026-12-13 | Every instruction fetch uses the elaboration-selected BIU or direct ROM path. | BIU routing is the default. Production remains ROM-only per DEC-012. |
| DEC-014 | Approved in implementation plan v2 | The new RTL lives in `configurable_cpu/`. The ROM window uses byte base and size parameters. An unmapped aligned fetch takes machine instruction access fault cause 1 with the address in mtval. The local CSR aperture is 16 aligned bytes. CSR version is 1.0. | Fixed-latency ROM is verified with a functional model. The target macro binding, physical input constraints and SoC address/protection values remain integration inputs. |
| DEC-015 | Confirmed, 2026-12-14 | Use the three-file VLSIT v3 layout and top-level names in §6.2. Keep the generated CSR at version 1.0 in same-clock mode. | The two historical variants keep their own interfaces. The production CPU elaborates one ROM route and has no design package. |
| DEC-016 | Implemented, 2026-12-14 | Optimize the three-file configurable CPU within the existing 16-instruction and latency contract. Decode instruction enables directly, separate control and alignment checks from writeback, and use existing stage boundaries for operand and branch comparison work. | ROM and APB timing, IRQ entry and return, exception timing and the generated CSR version stay as specified. Report the measured depth and area against the existing targets in §13.4. |

## 21. Glossary

| Term | Meaning |
|---|---|
| APB | Advanced Peripheral Bus |
| ALU | Arithmetic logic unit |
| ROM | Read-only memory |
| FSM | Finite-state machine |
| STA | Static Timing Analysis |
| Commit | Architectural update for one instruction |
| Macro | Technology-specific memory instance with characterized implementation views |

## 22. References used to shape this template

| Candidate | Evidence and use |
|---|---|
| [Ibex](https://github.com/lowRISC/ibex) | Qualified comparator with project-reported tape-outs and Apache-2.0 licensing. [Verification documentation](https://github.com/lowRISC/ibex/blob/master/doc/03_reference/verification.rst) supplies evidence of trace testing. Used for context about retirement comparison and stage tradeoffs only. |
| [SERV](https://github.com/olofk/serv) | ISC licence, field-programmable gate array ports and an ISA regression platform. Qualified context candidate. Bit-serial execution is outside this project's latency scope. |
| [Hummingbird E203 Chinese product documentation](https://www.riscv-mcu.com/product/e203.html) and [Gitee repository](https://gitee.com/riscv-mcu/e203_hbirdv2/blob/master/README.md?skip_mobile=true) | High-confidence documentation describes a two-stage implementation and simulation environment. The [Chinese discussion](https://www.riscv-mcu.com/topic/id/981.html) describes the additional memory/writeback interaction with medium confidence. Excluded as an APB timing comparator because the core uses another bus and overlaps pipeline stages. |
| [OpenTitan ROM controller theory](https://opentitan.org/book/hw/ip/rom_ctrl/doc/theory_of_operation.html) | Informative reference for a one-cycle ROM request-response boundary and separating a memory primitive from system logic. No source code or timing parameters are imported. |
