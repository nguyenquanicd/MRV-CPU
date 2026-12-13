---
module: "m_vlsit_mrv_cpu_biu"
top_specification: "../VLSIT_MRV_CPU_HDS.md"
revision: "0.2"
status: "Review Draft"
---

# M06. m_vlsit_mrv_cpu_biu module specification

[TOP specification](../VLSIT_MRV_CPU_HDS.md) defines common timing, interface ownership, and requirements.

## 1. Overview

Capture one memory command and drive stable APB setup and access signals. Detect qualified completion; return read data and error once through the selected handoff. Requirements: REQ-APB-001, REQ-APB-002, REQ-APB-003, REQ-RESET-001. Integration references: TOP §§6.3, 10.1 and 10.3.

## 2. Features

| Feature | Applicability | Requirement |
|---|---|---|
| APB | Applicable legal profiles per TOP §4 | REQ-APB-001, REQ-APB-002, REQ-APB-003, REQ-RESET-001 |

## 3. Functions

| Function ID | Trigger and observable result | Latency | Requirements |
|---|---|---|---|
| MFN-01 | Start one legal word access and hand off the response once | One SETUP and at least one ACCESS interval, plus handoff if retained | REQ-APB-001, REQ-APB-002, REQ-APB-003, REQ-RESET-001 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | Inputs | Outputs |
|---|---|---|---|---|
| Capture and phase | Function | Capture one memory command and drive stable APB setup and access signals. | Address, direction, write data and ready | Active command and completion metadata |
| Response handoff | Function | Detect qualified completion; return read data and error once through the selected handoff. | Active command and completion metadata | APB command pins and CPU completion/status |

State and storage: one APB command, phase, and read/error handoff storage as selected. The dashed blocks group local logic by function. They are a design view, with the existing shared datapath and stage placement mapped in TOP §5.5.

### 4.2 Block diagram

![m_vlsit_mrv_cpu_biu logic diagram](figures/logic_biu.svg)

~~~json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "logic_biu.drawio",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 60,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "APB",
      "(m_vlsit_mrv_cpu_biu)"
    ],
    "block_label": [
      "APB",
      "(m_vlsit_mrv_cpu_biu)"
    ],
    "block_row": [
      "APB (m_vlsit_mrv_cpu_biu)",
      "Capture one memory command and drive stable APB setup and access signals. Detect qualified completion; return read data and error once through the selected handoff.",
      "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    ]
  },
  "frame_row": [
    "APB frame",
    "Capture one memory command and drive stable APB setup and access signals. Detect qualified completion; return read data and error once through the selected handoff.",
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
        "Capture and phase",
        "(function)"
      ],
      "row": 0,
      "col": 0,
      "width": 200,
      "block_type": "function",
      "row_name": "Capture and phase",
      "function": "Capture one memory command and drive stable APB setup and access signals.",
      "source": "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    },
    {
      "key": "B",
      "label": [
        "Response handoff",
        "(function)"
      ],
      "row": 0,
      "col": 1,
      "width": 200,
      "block_type": "function",
      "row_name": "Response handoff",
      "function": "Detect qualified completion; return read data and error once through the selected handoff.",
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
      "active": "Parent -> Capture and phase",
      "signals": "Address, direction, write data and ready"
    },
    {
      "id": "DAT",
      "name": "Internal data/control",
      "category": "custom",
      "active": "Capture and phase -> Response handoff",
      "signals": "Active command and completion metadata"
    },
    {
      "id": "OUT",
      "name": "Output",
      "category": "custom",
      "active": "Response handoff -> Parent",
      "signals": "APB command pins and CPU completion/status"
    }
  ],
  "legend_note": "Dashed blocks represent logic functions within this module. The source tables list signals and responsibilities.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
~~~

[Editable draw.io source](figures/logic_biu.drawio).

## 5. Interface

### 5.1 Port table

The signals below come from the current RTL. Names and widths document the baseline interface before proposed changes.

| Port | Direction | Width | Function |
|---|---|---|---|
| i_clk | input | 1 | Baseline signal (see signal group below) |
| i_rst_n | input | 1 | Baseline signal (see signal group below) |
| i_addr | input | [31:0] | Baseline signal (see signal group below) |
| i_data_w | input | [31:0] | Baseline signal (see signal group below) |
| o_data_r | output | [31:0] | Baseline signal (see signal group below) |
| i_mem_r | input | 1 | Baseline signal (see signal group below) |
| i_mem_w | input | 1 | Baseline signal (see signal group below) |
| o_stall | output | 1 | Baseline signal (see signal group below) |
| o_busy | output | 1 | Baseline signal (see signal group below) |
| o_paddr | output | [31:0] | Baseline signal (see signal group below) |
| o_pwdata | output | [31:0] | Baseline signal (see signal group below) |
| i_prdata | input | [31:0] | Baseline signal (see signal group below) |
| o_pwrite | output | 1 | Baseline signal (see signal group below) |
| o_psel | output | 1 | Baseline signal (see signal group below) |
| o_penable | output | 1 | Baseline signal (see signal group below) |
| i_pready | input | 1 | Baseline signal (see signal group below) |
| o_pstrb | output | 4 | New APB4 write strobes |
| o_pprot | output | 3 | New APB4 protection attributes |
| i_pslverr / o_error | input / output | 1 each | Sampled APB error and qualified Core indication under DEC-002 |

### 5.2 Interface groups and protocol

Inputs and outputs form the groups shown in §4.1. Synchronous state uses CLK-CORE. The interrupt pin on the core is asynchronous. Pure combinational datapaths inherit timing from their parent stage. For handshake, validity, reset and ordering, see TOP §§6.3, 10.1 and 10.3.

## 6. Parameters

APB4 protection follows TOP §8 and DEC-008. Error sampling and reset-only Core halt follow DEC-002. `PARA_FETCH_VIA_BIU` enables the instruction lane at elaboration. `PARA_ROM_SYNC` selects instruction capture when the lane is instantiated. PARA_TIMER_W is 1–32 (default 20), PARA_TIMER_DIV is positive and bypasses divider storage at 1, and PARA_TIMER_IRQ_EN controls the independent local timer interrupt. The enable and prescaler logic use CLK-CORE. The 32-bit command is masked to the configured W bits before the nonzero check.

## 7. FSMs

The encoded APB controller has three phases. On the last ACCESS edge it captures data/error and returns to IDLE. A registered response-valid bit is separate from the phase.

| Phase | PSEL / PENABLE | Action |
|---|---|---|
| IDLE | 0 / 0 | Accept a new command only when no previous response is pending. Hand off a held response once, then clear response-valid. No same-edge command replacement is required. |
| SETUP | 1 / 0 | Keep command stable and enter ACCESS on the next rising edge. |
| ACCESS | 1 / 1 | Hold on not-ready. On ready sample error and successful read data, set response-valid and return to IDLE. |

Reset overrides completion, clears phase controls and local response validity, and suppresses Core commit/fault entry on that edge. The response register holds status/data until consumed or reset. The Core consumes the held status at the same architectural edge as the prior registered-handoff design. The current error policy still holds the faulting PC and asserts o_fault until reset. A direct ready-edge handoff is an independent timing experiment under DEC-005.

<!-- FSM-DIAGRAM:apb4_biu -->
![APB4 BIU three phases with registered response-valid handoff](../figures/fsm/fsm_apb4_biu.svg)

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

*Figure 10-5. APB4 BIU three phases with registered response-valid handoff. Source: `../figures/fsm/fsm_apb4_biu.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:apb4_biu -->

<!-- FSM-DIAGRAM:internal_timer -->
![BIU local timer: start, prescaled expiry and cancel](../figures/fsm/fsm_internal_timer.svg)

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

*Figure 10-7. BIU local timer: start, prescaled expiry and cancel. Source: `../figures/fsm/fsm_internal_timer.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:internal_timer -->

#### Selected BIU paths and timer FSM

With `PARA_FETCH_VIA_BIU=1`, the BIU instantiates the instruction adapter from M02 and services fetch independently of external APB4. With `PARA_FETCH_VIA_BIU=0`, the BIU instruction lane is omitted. Local data and APB4 use the same BIU contract in both builds. APB4 owns only external data. A local data hit selects the timer or IRQ window; it bypasses external PSEL. No local transaction can duplicate an APB transaction. Decode the local aperture before remote issue.

The timer diagram shows logical IDLE, COUNT and EXPIRE views. There is no timer enum register: busy is count != 0 and expiry is sticky. Reset clears state. A nonzero qualified timer command restarts count and divider; zero cancels. Both override a concurrent tick. COUNT waits for its tick and decrements. The last tick latches expiry, and EXPIRE holds it until new command or reset. With the timer interrupt enabled, expiry presents a local level. WFI, ISR execution and APB waits leave the timer clock running. See [delay and wake](../figures/WF-016.svg), [polled timeout](../figures/WF-017.svg), and [width masking / divider bypass](../figures/WF-018.svg).

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| WF-006 | MFN-01 | Representative operation | See TOP §10.3 | [TOP waveform](../figures/WF-006.svg) |

The TOP waveform set defines the shared interface corner cases and has the waveform sources.

## 9. Registers used

Local control groups are defined in [the CSR workbook](../MRV_CPU_CSR.xlsx): timer command/status, IRQ window and version. External APB peripheral controls remain outside the CPU.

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
