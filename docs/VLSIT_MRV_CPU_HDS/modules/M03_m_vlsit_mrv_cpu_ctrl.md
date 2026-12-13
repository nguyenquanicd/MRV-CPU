---
module: "m_vlsit_mrv_cpu_ctrl"
top_specification: "../VLSIT_MRV_CPU_HDS.md"
revision: "0.1"
status: "Review Draft"
---

# M03. m_vlsit_mrv_cpu_ctrl module specification

[TOP specification](../VLSIT_MRV_CPU_HDS.md) defines common timing, interface ownership, and requirements.

## 1. Overview

Match opcode and function fields and select operands, immediate and ALU operation. Check enabled instruction and register profile. Permit only legal branch, writeback or memory side effects. Requirements: REQ-FUNC-001, REQ-ISA-001. Integration references: TOP §9.1.

## 2. Features

| Feature | Applicability | Requirement |
|---|---|---|
| Decode | Applicable legal profiles per TOP §4 | REQ-FUNC-001, REQ-ISA-001 |

## 3. Functions

| Function ID | Trigger and observable result | Latency | Requirements |
|---|---|---|---|
| MFN-01 | Apply exact decode and qualify every side effect with register/profile legality | Combinational within the selected decode stage | REQ-FUNC-001, REQ-ISA-001 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | Inputs | Outputs |
|---|---|---|---|---|
| Decode instruction | Function | Match opcode and function fields and select operands, immediate and ALU operation. | Instruction fields and comparator condition | Instruction class, valid operands and operation |
| Side effect gating | Function | Check enabled instruction and register profile. Permit only legal branch, writeback or memory side effects. | Instruction class, valid operands and operation | PC, ALU, memory and writeback control |

State and storage: combinational decode, no local state. The dashed blocks group local logic by function. They are a design view, with the existing shared datapath and stage placement mapped in TOP §5.5.

### 4.2 Block diagram

![m_vlsit_mrv_cpu_ctrl logic diagram](figures/logic_ctrl.svg)

~~~json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "logic_ctrl.drawio",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 60,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "Decode",
      "(m_vlsit_mrv_cpu_ctrl)"
    ],
    "block_label": [
      "Decode",
      "(m_vlsit_mrv_cpu_ctrl)"
    ],
    "block_row": [
      "Decode (m_vlsit_mrv_cpu_ctrl)",
      "Match opcode and function fields and select operands, immediate and ALU operation. Check enabled instruction and register profile. Permit only legal branch, writeback or memory side effects.",
      "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    ]
  },
  "frame_row": [
    "Decode frame",
    "Match opcode and function fields and select operands, immediate and ALU operation. Check enabled instruction and register profile. Permit only legal branch, writeback or memory side effects.",
    "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
  ],
  "frame_interfaces": [
    "IN",
    "OUT"
  ],
  "blocks": [
    {
      "key": "A",
      "label": [
        "Decode instruction",
        "(function)"
      ],
      "row": 0,
      "col": 0,
      "width": 200,
      "block_type": "function",
      "row_name": "Decode instruction",
      "function": "Match opcode and function fields and select operands, immediate and ALU operation.",
      "source": "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    },
    {
      "key": "B",
      "label": [
        "Side effect gating",
        "(function)"
      ],
      "row": 0,
      "col": 1,
      "width": 200,
      "block_type": "function",
      "row_name": "Side effect gating",
      "function": "Check enabled instruction and register profile. Permit only legal branch, writeback or memory side effects.",
      "source": "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    }
  ],
  "connectors": [
    {
      "id": "DAT",
      "src": "A",
      "src_side": "R",
      "dst": "B",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "IN",
      "block": "A",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "IN",
        "Input"
      ]
    },
    {
      "id": "OUT",
      "block": "B",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "OUT",
        "Result"
      ]
    }
  ],
  "interfaces": [
    {
      "id": "IN",
      "name": "Input",
      "category": "custom",
      "active": "Parent -> Decode instruction",
      "signals": "Instruction fields and comparator condition"
    },
    {
      "id": "DAT",
      "name": "Internal data/control",
      "category": "custom",
      "active": "Decode instruction -> Side effect gating",
      "signals": "Instruction class, valid operands and operation"
    },
    {
      "id": "OUT",
      "name": "Output",
      "category": "custom",
      "active": "Side effect gating -> Parent",
      "signals": "PC, ALU, memory and writeback control"
    }
  ],
  "legend_note": "Dashed blocks represent logic functions within this module. The source tables list signals and responsibilities.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
~~~

[Editable draw.io source](figures/logic_ctrl.drawio).

## 5. Interface

### 5.1 Port table

The following baseline pin inventory is retained for comparison. The revision also needs outputs for machine CSR operation, MRET, WFI, and decode-illegal qualification; pin ownership is part of DEC-004.

| Port | Direction | Width | Function |
|---|---|---|---|
| i_inst | input | [31:0] | Baseline signal (see signal group below) |
| i_br_eq | input | 1 | Baseline signal (see signal group below) |
| i_biu_stall | input | 1 | Baseline signal (see signal group below) |
| o_imm_sel | output | [ 4:0] | Baseline signal (see signal group below) |
| o_alu_sel | output | [ 3:0] | Baseline signal (see signal group below) |
| o_pc_sel | output | [ 1:0] | Baseline signal (see signal group below) |
| o_jalr | output | 1 | Baseline signal (see signal group below) |
| o_reg_wen | output | 1 | Baseline signal (see signal group below) |
| o_b_sel | output | 1 | Baseline signal (see signal group below) |
| o_a_sel | output | 1 | Baseline signal (see signal group below) |
| o_mem_w | output | 1 | Baseline signal (see signal group below) |
| o_mem_r | output | 1 | Baseline signal (see signal group below) |
| o_wb_sel | output | [ 1:0] | Baseline signal (see signal group below) |

### 5.2 Interface groups and protocol

Inputs and outputs form the groups shown in §4.1. Synchronous state uses CLK-CORE. The interrupt pin on the core is asynchronous. Pure combinational datapaths inherit timing from their parent stage. For handshake, validity, reset and ordering, see TOP §9.1.

## 6. Parameters

Decode exactly the 16 encodings in TOP §9.1. The control profile fixes 16 register addresses and includes three bit-immediate operations. Match exact System encodings and qualify traps before architectural side effects.

## 7. FSMs

None: this module contains combinational decode and qualification.

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| WF-005 | MFN-01 | Representative operation | See TOP §10.3 | [TOP waveform](../figures/WF-005.svg) |

The TOP waveform set defines the shared interface corner cases and has the waveform sources.

## 9. Registers used

No software-visible CSR. Internal state is described in §4.1.

## 10. PPA

| Clock domain | Target frequency | Depth target | Deepest path | Decision |
|---|---|---|---|---|
| CLK-CORE | 800 MHz system target | FREQ-001 | See TOP §13.2; isolated module estimate pending measurement | Evaluate actual profile after synthesis and target-library timing. |

## 11. Reset, errors and corner cases

Apply TOP §§7, 10 and 12. A reset edge invalidates any result that has not committed; combinational blocks have no reset state.

## 12. Verification notes

Functional equivalence and profile-specific latency checks follow TOP §§15 and 19. Check MFN-01 with the associated TOP tests and confirm that timing considers the correct launch and capture points.

## 13. Open items

The unresolved design assumptions in TOP §20 apply. Per-module sign-off is deferred until module interfaces, timing and applicable controller FSM views are approved.
