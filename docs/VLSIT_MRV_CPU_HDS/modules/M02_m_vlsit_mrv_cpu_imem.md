---
module: "m_vlsit_mrv_cpu_imem"
top_specification: "../VLSIT_MRV_CPU_HDS.md"
revision: "0.4"
status: "Review Draft"
---

# M02. m_vlsit_mrv_cpu_imem module specification

[TOP specification](../VLSIT_MRV_CPU_HDS.md) defines common timing, interface ownership, and requirements.

## 1. Overview

Check the byte address window, form a word index and qualify the request to the on-chip ROM. Select combinational capture or bind one registered macro response to its request. That selection is fixed at elaboration and applies to every instruction fetch. Requirements: REQ-ROM-001, REQ-ROM-002, REQ-FETCH-001, REQ-RESET-001. Integration references: TOP §§6.3, 10.3 and 10.5.

## 2. Features

| Feature | Applicability | Requirement |
|---|---|---|
| Fetch | Applicable legal profiles per TOP §4 | REQ-ROM-001, REQ-ROM-002, REQ-FETCH-001, REQ-RESET-001 |

## 3. Functions

| Function ID | Trigger and observable result | Latency | Requirements |
|---|---|---|---|
| MFN-01 | On a qualified fetch, provide the corresponding word or invalidate it after reset or redirect | Same capture interval for combinational ROM; macro edge timing per DEC-001 | REQ-ROM-001, REQ-ROM-002, REQ-FETCH-001, REQ-RESET-001 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | Inputs | Outputs |
|---|---|---|---|---|
| Address and access | Function | Check the byte address window, form a word index and qualify the selected ROM request. | PC, fetch qualifier and ROM profile | Word address, request and response tag |
| Response binding | Function | Select combinational capture or bind one registered macro response to its request. | Word address, request and response tag | Qualified instruction and discard status |

State and storage: at most one pending request/address association in macro mode. The dashed blocks group local logic by function. They are a design view, with the existing shared datapath and stage placement mapped in TOP §5.5.

### 4.2 Block diagram

![m_vlsit_mrv_cpu_imem logic diagram](figures/logic_imem.svg)

~~~json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "logic_imem.drawio",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 60,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "Fetch",
      "(m_vlsit_mrv_cpu_imem)"
    ],
    "block_label": [
      "Fetch",
      "(m_vlsit_mrv_cpu_imem)"
    ],
    "block_row": [
      "Fetch (m_vlsit_mrv_cpu_imem)",
      "Check the byte address window, form a word index and qualify the selected ROM request. Select combinational capture or bind one registered macro response to its request.",
      "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    ]
  },
  "frame_row": [
    "Fetch frame",
    "Check the byte address window, form a word index and qualify the selected ROM request. Select combinational capture or bind one registered macro response to its request.",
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
        "Address and access",
        "(function)"
      ],
      "row": 0,
      "col": 0,
      "width": 200,
      "block_type": "function",
      "row_name": "Address and access",
      "function": "Check the byte address window, form a word index and qualify the selected ROM request.",
      "source": "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    },
    {
      "key": "B",
      "label": [
        "Response binding",
        "(function)"
      ],
      "row": 0,
      "col": 1,
      "width": 200,
      "block_type": "function",
      "row_name": "Response binding",
      "function": "Select combinational capture or bind one registered macro response to its request.",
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
      "active": "Parent -> Address and access",
      "signals": "PC, fetch qualifier and ROM profile"
    },
    {
      "id": "DAT",
      "name": "Internal data/control",
      "category": "custom",
      "active": "Address and access -> Response binding",
      "signals": "Word address, request and response tag"
    },
    {
      "id": "OUT",
      "name": "Output",
      "category": "custom",
      "active": "Response binding -> Parent",
      "signals": "Qualified instruction and discard status"
    }
  ],
  "legend_note": "Dashed blocks represent logic functions within this module. The source tables list signals and responsibilities.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
~~~

[Editable draw.io source](figures/logic_imem.drawio).

## 5. Interface

### 5.1 Port table

The parent is the BIU when `PARA_FETCH_VIA_BIU=1`, or the top-level wrapper when `PARA_FETCH_VIA_BIU=0`. Both placements use the same instruction request and response contract.

| Port | Direction | Width | Function |
|---|---|---|---|
| i_clk / i_rst_n | input | 1 each | Clock and local validity reset |
| i_req / i_addr | input | 1 / 32 | CPU fetch qualifier and byte address |
| i_flush | input | 1 | Invalidate response association |
| o_rom_req / o_rom_addr | output | 1 / 32 | ROM qualifier and address on the logical wrapper interface |
| i_rom_data | input | 32 | Instruction word with the configured profile latency |
| o_inst / o_inst_valid | output | 32 / 1 | Qualified instruction to core |

### 5.2 Interface groups and protocol

Inputs and outputs form the groups shown in §4.1. Synchronous state uses CLK-CORE. The interrupt pin on the core is asynchronous. Pure combinational datapaths inherit timing from their parent stage. For handshake, validity, reset and ordering, see TOP §§6.3, 10.3 and 10.5.

## 6. Parameters

PARA_ROM_SYNC selects the capture contract. Target macro pin mapping and ROM depth are open.

## 7. FSMs

The drawing covers the synchronous ROM macro profile as a logical view. PENDING and VALID are derived from an outstanding bit and buffered-word-valid bit, with a discard bit for a canceled request. No separate ROM enum register is required. With combinational ROM, the adapter qualifies the current address/data directly and has no response-state FSM. The Core remains at its fetch boundary until an instruction is accepted.

| State | Valid state and output | Transition |
|---|---|---|
| `ENUM_ST_IDLE` | No current macro association. No instruction response is valid. | A qualified request launches the macro access and records its address/epoch. Go to `ENUM_ST_PENDING`. |
| `ENUM_ST_PENDING` | At most one macro response is expected. A recorded discard bit disqualifies an old response. | Wait for the macro. A valid matching response can be consumed at the same CPU edge and return to IDLE. If not consumed, latch it and go to VALID. A stale response is drained and returns to IDLE without a CPU transfer. |
| `ENUM_ST_VALID` | One accepted response is buffered and kept stable until the Core consumes it or flushes it. | Go to IDLE on consume or flush. Hold if the Core is stalled. |

**G1 reset** returns to IDLE, clears buffered data validity and invalidates the old request association. A residual macro output from before reset is unqualified. The next request can start only when that old output cannot be mistaken for its response under the fixed-latency wrapper contract. Reset does not modify ROM contents.

A redirect (`i_flush`), including an interrupt admitted by the Core, suppresses same-edge acceptance. In PENDING it drops a coincident response and returns to IDLE. If the response has not arrived, it sets discard and drains the old slot before a replacement request. A flush in VALID drops the buffered word. A pending interrupt that is not admitted leaves the fetch eligible. Active synchronous reset overrides all of these actions and drops a coincident response. See TOP §10.3.1 for the subsequent-port timing and the target macro reset contract. An unmapped-address response/fault and macro-specific valid timing remain open under DEC-003. The direct response-to-Core path enables the proposed $E_2$ acceptance.

Route-specific synchronous diagrams share this state table. Their exact guards are in the [BIU view](../figures/fsm/fsm_fetch_biu_macro.md) and [direct view](../figures/fsm/fsm_fetch_direct_macro.md). Both combinational placements use the stateless decision in TOP §10.3.1.

<!-- FSM-DIAGRAM:rom_adapter -->
![BIU synchronous ROM lane and stale-response suppression](../figures/fsm/fsm_fetch_biu_macro.svg)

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

*Figure 10-4. BIU synchronous ROM lane and stale-response suppression. Source: `../figures/fsm/fsm_fetch_biu_macro.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:rom_adapter -->

#### Instruction request and response

Capture or bypass the addressed 32-bit word through the selected instruction route without allocating an APB command. In the synchronous profile a still-current macro response can be accepted directly or held in one slot. Address/epoch and discard status belong to the same request. See [combinational bypass](../figures/WF-013.svg) and [macro response](../figures/WF-003.svg).

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| WF-003 | MFN-01 | Representative operation | See TOP §10.3 | [TOP waveform](../figures/WF-003.svg) |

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
