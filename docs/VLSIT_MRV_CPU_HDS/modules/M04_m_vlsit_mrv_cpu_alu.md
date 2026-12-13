---
module: "m_vlsit_mrv_cpu_alu"
top_specification: "../VLSIT_MRV_CPU_HDS.md"
revision: "0.1"
status: "Review Draft"
---

# M04. m_vlsit_mrv_cpu_alu module specification

[TOP specification](../VLSIT_MRV_CPU_HDS.md) defines common timing, interface ownership, and requirements.

## 1. Overview

Compute add/subtract with grouped carry and compute logical and immediate bit candidates in parallel. Select the result defined by the decoded operation. Requirements: REQ-FUNC-001, REQ-ISA-001, REQ-PERF-001. Integration references: TOP §§5.5, 9.1 and 13.2.

## 2. Features

| Feature | Applicability | Requirement |
|---|---|---|
| ALU result | Applicable legal profiles per TOP §4 | REQ-FUNC-001, REQ-ISA-001, REQ-PERF-001 |

## 3. Functions

| Function ID | Trigger and observable result | Latency | Requirements |
|---|---|---|---|
| MFN-01 | Return the selected 32-bit sum, upper immediate or supported bit result | Combinational in Execute | REQ-FUNC-001, REQ-ISA-001, REQ-PERF-001 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | Inputs | Outputs |
|---|---|---|---|---|
| Carry and bit paths | Function | Compute add/subtract with grouped carry and compute logical and immediate bit candidates in parallel. | Operands, ALU operation and bit index | Arithmetic and logic candidates |
| Result selection | Function | Select the result defined by the decoded operation. | Arithmetic and logic candidates | 32-bit arithmetic or logic result |

State and storage: combinational results, no local state. The dashed blocks group local logic by function. They are a design view, with the existing shared datapath and stage placement mapped in TOP §5.5.

### 4.2 Block diagram

![m_vlsit_mrv_cpu_alu logic diagram](figures/logic_alu.svg)

~~~json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "logic_alu.drawio",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 60,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "ALU result",
      "(m_vlsit_mrv_cpu_alu)"
    ],
    "block_label": [
      "ALU result",
      "(m_vlsit_mrv_cpu_alu)"
    ],
    "block_row": [
      "ALU result (m_vlsit_mrv_cpu_alu)",
      "Compute add/subtract with grouped carry and compute logical and immediate bit candidates in parallel. Select the result defined by the decoded operation.",
      "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    ]
  },
  "frame_row": [
    "ALU result frame",
    "Compute add/subtract with grouped carry and compute logical and immediate bit candidates in parallel. Select the result defined by the decoded operation.",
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
        "Carry and bit paths",
        "(function)"
      ],
      "row": 0,
      "col": 0,
      "width": 200,
      "block_type": "function",
      "row_name": "Carry and bit paths",
      "function": "Compute add/subtract with grouped carry and compute logical and immediate bit candidates in parallel.",
      "source": "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    },
    {
      "key": "B",
      "label": [
        "Result selection",
        "(function)"
      ],
      "row": 0,
      "col": 1,
      "width": 200,
      "block_type": "function",
      "row_name": "Result selection",
      "function": "Select the result defined by the decoded operation.",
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
      "active": "Parent -> Carry and bit paths",
      "signals": "Operands, ALU operation and bit index"
    },
    {
      "id": "DAT",
      "name": "Internal data/control",
      "category": "custom",
      "active": "Carry and bit paths -> Result selection",
      "signals": "Arithmetic and logic candidates"
    },
    {
      "id": "OUT",
      "name": "Output",
      "category": "custom",
      "active": "Result selection -> Parent",
      "signals": "32-bit arithmetic or logic result"
    }
  ],
  "legend_note": "Dashed blocks represent logic functions within this module. The source tables list signals and responsibilities.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
~~~

[Editable draw.io source](figures/logic_alu.drawio).

## 5. Interface

### 5.1 Port table

The signals below come from the current RTL. Names and widths document the baseline interface before proposed changes.

| Port | Direction | Width | Function |
|---|---|---|---|
| i_data_a | input | [31:0] | Baseline signal (see signal group below) |
| i_data_b | input | [31:0] | Baseline signal (see signal group below) |
| i_sel | input | [ 3:0] | Baseline signal (see signal group below) |
| o_data | output | [31:0] | Baseline signal (see signal group below) |

### 5.2 Interface groups and protocol

Inputs and outputs form the groups shown in §4.1. Synchronous state uses CLK-CORE. The interrupt pin on the core is asynchronous. Pure combinational datapaths inherit timing from their parent stage. For handshake, validity, reset and ordering, see TOP §§5.5, 9.1 and 13.2.

## 6. Parameters

The control profile retains the paths needed for ADDI/address generation, BSETI, BCLRI and BEXTI. Baseline-only RV32 ALU operations are excluded. The compare/target paths must meet TOP §13.

## 7. FSMs

None: the computation is combinational and its output is registered by the schedule where required.

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| WF-002 | MFN-01 | Representative operation | See TOP §10.3 | [TOP waveform](../figures/WF-002.svg) |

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
