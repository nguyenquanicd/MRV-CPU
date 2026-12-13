---
module: "m_vlsit_mrv_cpu_regfile"
top_specification: "../VLSIT_MRV_CPU_HDS.md"
revision: "0.1"
status: "Review Draft"
---

# M05. m_vlsit_mrv_cpu_regfile module specification

[TOP specification](../VLSIT_MRV_CPU_HDS.md) defines common timing, interface ownership, and requirements.

## 1. Overview

Decode a qualified write address, store payload and record validity for each implemented word. Select both source words and return zero for x0, invalid or absent entries. Requirements: REQ-FUNC-001, REQ-ISA-001, REQ-RESET-001. Integration references: TOP §§5.5 and 9.1.

## 2. Features

| Feature | Applicability | Requirement |
|---|---|---|
| Register file | Applicable legal profiles per TOP §4 | REQ-FUNC-001, REQ-ISA-001, REQ-RESET-001 |

## 3. Functions

| Function ID | Trigger and observable result | Latency | Requirements |
|---|---|---|---|
| MFN-01 | Return qualified operands and perform at most one architectural write at a commit edge | Combinational reads, rising-edge write | REQ-FUNC-001, REQ-ISA-001, REQ-RESET-001 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | Inputs | Outputs |
|---|---|---|---|---|
| Address and storage | Function | Decode a qualified write address, store payload and record validity for each implemented word. | Write payload, write enable and register addresses | Data words, validity state and read addresses |
| Read data gating | Function | Select both source words and return zero for x0, invalid or absent entries. | Data words, validity state and read addresses | Two architectural source operands |

State and storage: 32-bit words for implemented writable registers and validity flags. The dashed blocks group local logic by function. They are a design view, with the existing shared datapath and stage placement mapped in TOP §5.5.

### 4.2 Block diagram

![m_vlsit_mrv_cpu_regfile logic diagram](figures/logic_regfile.svg)

~~~json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "logic_regfile.drawio",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 60,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "Register file",
      "(m_vlsit_mrv_cpu_regfile)"
    ],
    "block_label": [
      "Register file",
      "(m_vlsit_mrv_cpu_regfile)"
    ],
    "block_row": [
      "Register file (m_vlsit_mrv_cpu_regfile)",
      "Decode a qualified write address, store payload and record validity for each implemented word. Select both source words and return zero for x0, invalid or absent entries.",
      "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    ]
  },
  "frame_row": [
    "Register file frame",
    "Decode a qualified write address, store payload and record validity for each implemented word. Select both source words and return zero for x0, invalid or absent entries.",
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
        "Address and storage",
        "(function)"
      ],
      "row": 0,
      "col": 0,
      "width": 200,
      "block_type": "function",
      "row_name": "Address and storage",
      "function": "Decode a qualified write address, store payload and record validity for each implemented word.",
      "source": "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    },
    {
      "key": "B",
      "label": [
        "Read data gating",
        "(function)"
      ],
      "row": 0,
      "col": 1,
      "width": 200,
      "block_type": "function",
      "row_name": "Read data gating",
      "function": "Select both source words and return zero for x0, invalid or absent entries.",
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
      "active": "Parent -> Address and storage",
      "signals": "Write payload, write enable and register addresses"
    },
    {
      "id": "DAT",
      "name": "Internal data/control",
      "category": "custom",
      "active": "Address and storage -> Read data gating",
      "signals": "Data words, validity state and read addresses"
    },
    {
      "id": "OUT",
      "name": "Output",
      "category": "custom",
      "active": "Read data gating -> Parent",
      "signals": "Two architectural source operands"
    }
  ],
  "legend_note": "Dashed blocks represent logic functions within this module. The source tables list signals and responsibilities.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
~~~

[Editable draw.io source](figures/logic_regfile.drawio).

## 5. Interface

### 5.1 Port table

The signals below come from the current RTL. Names and widths document the baseline interface before proposed changes.

| Port | Direction | Width | Function |
|---|---|---|---|
| i_clk | input | 1 | Baseline signal (see signal group below) |
| i_rst_n | input | 1 | Baseline signal (see signal group below) |
| i_rs_w | input | [ 4:0] | Baseline signal (see signal group below) |
| i_rs_r1 | input | [ 4:0] | Baseline signal (see signal group below) |
| i_rs_r2 | input | [ 4:0] | Baseline signal (see signal group below) |
| i_data_w | input | [31:0] | Baseline signal (see signal group below) |
| i_reg_wen | input | 1 | Baseline signal (see signal group below) |
| o_data_r1 | output | [31:0] | Baseline signal (see signal group below) |
| o_data_r2 | output | [31:0] | Baseline signal (see signal group below) |

### 5.2 Interface groups and protocol

Inputs and outputs form the groups shown in §4.1. Synchronous state uses CLK-CORE. The interrupt pin on the core is asynchronous. Pure combinational datapaths inherit timing from their parent stage. For handshake, validity, reset and ordering, see TOP §§5.5 and 9.1.

## 6. Parameters

The proposed control profile uses x0–x15. x0 stays zero. The larger legacy register profile is not counted in this build.

## 7. FSMs

None: per-register write enables and reset validity have no controller FSM.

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
