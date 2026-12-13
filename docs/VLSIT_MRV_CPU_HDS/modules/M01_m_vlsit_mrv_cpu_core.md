---
module: "m_vlsit_mrv_cpu_core"
top_specification: "../VLSIT_MRV_CPU_HDS.md"
revision: "0.1"
status: "Review Draft"
---

# M01. m_vlsit_mrv_cpu_core module specification

[TOP specification](../VLSIT_MRV_CPU_HDS.md) defines common timing, interface ownership, and requirements.

## 1. Overview

Select profile, admit one instruction, and arbitrate pending interrupt at the boundary. Capture selected payload boundaries and update architectural state only at a legal commit. Requirements: REQ-PARAM-001, REQ-FUNC-001, REQ-INT-001, REQ-INT-002, REQ-FETCH-001, REQ-RESET-001, REQ-FAULT-001. Integration references: TOP §§4, 5.5, 6.4 and 10.

## 2. Features

| Feature | Applicability | Requirement |
|---|---|---|
| Issue | Applicable legal profiles per TOP §4 | REQ-PARAM-001, REQ-FUNC-001, REQ-INT-001, REQ-INT-002, REQ-FETCH-001, REQ-RESET-001, REQ-FAULT-001 |

## 3. Functions

| Function ID | Trigger and observable result | Latency | Requirements |
|---|---|---|---|
| MFN-01 | Issue on a free boundary; retire on successful completion or enter the selected fault route | 1–4 base cycles plus ROM/APB overhead | REQ-PARAM-001, REQ-FUNC-001, REQ-INT-001, REQ-INT-002, REQ-FETCH-001, REQ-RESET-001, REQ-FAULT-001 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | Inputs | Outputs |
|---|---|---|---|---|
| Accept and schedule | Function | Select profile, admit one instruction, and arbitrate pending interrupt at the boundary. | Instruction, mode, pending event and PC | Admitted instruction, stage enables and saved PC |
| Execute and commit | Function | Capture selected payload boundaries and update architectural state only at a legal commit. | Admitted instruction, stage enables and saved PC | Commit, next PC, register write and memory command |

State and storage: one active instruction, with PC and interrupt state and profile-selected valid payload registers. The dashed blocks group local logic by function. They are a design view, with the existing shared datapath and stage placement mapped in TOP §5.5.

### 4.2 Block diagram

![m_vlsit_mrv_cpu_core logic diagram](figures/logic_core.svg)

~~~json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "logic_core.drawio",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 60,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "Issue",
      "(m_vlsit_mrv_cpu_core)"
    ],
    "block_label": [
      "Issue",
      "(m_vlsit_mrv_cpu_core)"
    ],
    "block_row": [
      "Issue (m_vlsit_mrv_cpu_core)",
      "Select profile, admit one instruction, and arbitrate pending interrupt at the boundary. Capture selected payload boundaries and update architectural state only at a legal commit.",
      "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    ]
  },
  "frame_row": [
    "Issue frame",
    "Select profile, admit one instruction, and arbitrate pending interrupt at the boundary. Capture selected payload boundaries and update architectural state only at a legal commit.",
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
        "Accept and schedule",
        "(function)"
      ],
      "row": 0,
      "col": 0,
      "width": 200,
      "block_type": "function",
      "row_name": "Accept and schedule",
      "function": "Select profile, admit one instruction, and arbitrate pending interrupt at the boundary.",
      "source": "Module architecture and TOP \u00a7\u00a75, 10 and 14.2"
    },
    {
      "key": "B",
      "label": [
        "Execute and commit",
        "(function)"
      ],
      "row": 0,
      "col": 1,
      "width": 200,
      "block_type": "function",
      "row_name": "Execute and commit",
      "function": "Capture selected payload boundaries and update architectural state only at a legal commit.",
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
      "active": "Parent -> Accept and schedule",
      "signals": "Instruction, mode, pending event and PC"
    },
    {
      "id": "DAT",
      "name": "Internal data/control",
      "category": "custom",
      "active": "Accept and schedule -> Execute and commit",
      "signals": "Admitted instruction, stage enables and saved PC"
    },
    {
      "id": "OUT",
      "name": "Output",
      "category": "custom",
      "active": "Execute and commit -> Parent",
      "signals": "Commit, next PC, register write and memory command"
    }
  ],
  "legend_note": "Dashed blocks represent logic functions within this module. The source tables list signals and responsibilities.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
~~~

[Editable draw.io source](figures/logic_core.drawio).

## 5. Interface

### 5.1 Port table

Proposed logical port contract; final identifiers and qualification are subject to DEC-004.

| Port | Direction | Width | Function |
|---|---|---|---|
| i_clk / i_rst_n | input | 1 each | Clock and synchronous reset |
| i_interrupt | input | PARA_IRQ_NUM | Asynchronous source to the core synchronizer |
| o_imem_addr / o_imem_req | output | 32 / 1 | Fetch address and request |
| i_imem_data / i_imem_valid | input | 32 / 1 | Qualified response from instruction adapter |
| o_mem_addr / o_mem_wdata | output | 32 / 32 | Effective address and store data |
| o_mem_rd / o_mem_wr | output | 1 each | One active memory operation qualifier |
| i_mem_rdata / i_mem_done / i_mem_error | input | 32 / 1 / 1 | BIU response and successful/error completion |
| o_fault | output | 1 | Sticky APB fault. Cleared only by synchronous reset. |

### 5.2 Interface groups and protocol

Inputs and outputs form the groups shown in §4.1. Synchronous state uses CLK-CORE. The interrupt pin on the core is asynchronous. Pure combinational datapaths inherit timing from their parent stage. For handshake, validity, reset and ordering, see TOP §§4, 5.5, 6.4 and 10.

## 6. Parameters

PARA_MULTI_CYCLE, PARA_MULTI_CYCLES, PARA_IRQ_NUM, PARA_IRQ_NEST_DEPTH and reset/mtvec base per TOP §8.

## 7. FSMs

All states sample events on the rising edge of `i_clk`. The schedules have one instruction in flight. The symbolic predicates in each diagram's `CONDITION_MAPPING` tab specify the behavior. They do not freeze new RTL signal names.

| Profile | Reset / instruction boundary | Ordered states before returning to boundary | Where the APB hold applies |
|---|---|---|---|
| CFG-M2, `PARA_MULTI_CYCLES=2` | `ENUM_ST_FDEC` | `ENUM_ST_FDEC` → `ENUM_ST_XCOMMIT` | `ENUM_ST_XCOMMIT` |
| CFG-M3, `PARA_MULTI_CYCLES=3` | `ENUM_ST_FETCH` | `ENUM_ST_FETCH` → `ENUM_ST_DECODE` → `ENUM_ST_XCOMMIT` | `ENUM_ST_XCOMMIT` |
| CFG-M4, `PARA_MULTI_CYCLES=4` | `ENUM_ST_FETCH` | `ENUM_ST_FETCH` → `ENUM_ST_DECODE` → `ENUM_ST_EXEC` → `ENUM_ST_COMMIT` | `ENUM_ST_COMMIT` |

| State | Normal action | Exit or hold |
|---|---|---|
| `ENUM_ST_FDEC` | Accept a qualified instruction and capture decoded operands, controls and PC association together | Advance to `ENUM_ST_XCOMMIT` on a valid instruction with no interrupt taken. Hold for ROM or on an interrupt redirect. |
| `ENUM_ST_FETCH` | Accept a qualified instruction word and its PC association | Advance to `ENUM_ST_DECODE` on a valid instruction with no interrupt taken. Hold for ROM or on an interrupt redirect. |
| `ENUM_ST_DECODE` | Capture operands, controls and the instruction identity | Advance to `ENUM_ST_XCOMMIT` in CFG-M3 or `ENUM_ST_EXEC` in CFG-M4. Latch a newly detected interrupt as pending. |
| `ENUM_ST_EXEC` | Capture the ALU result and result controls | Advance to `ENUM_ST_COMMIT`. Latch a newly detected interrupt as pending. |
| `ENUM_ST_XCOMMIT` | Execute and retire the current instruction, or send the memory command once | Retire and return to boundary on non-memory completion or successful BIU response. Hold while its BIU response is outstanding. |
| `ENUM_ST_COMMIT` | Retire the captured result, or send the memory command once | Same completion rule as `ENUM_ST_XCOMMIT`. The held registered descriptor cannot be issued twice. |
| `ENUM_ST_FAULT` | Preserve the faulting PC and assert o_fault. Inhibit new fetches, APB requests, register writes, retirement and IRQ entry. | Hold until synchronous reset. |

| Event / priority | Condition and action |
|---|---|
| **G1 Reset** | On a rising edge with `i_rst_n=0`, return to the profile's initial boundary, set PC to the reset vector, clear the IRQ pending bit and invalidate instruction and memory ownership. Do not commit locally even if BIU completion or IRQ occurs at that edge. |
| **Interrupt at boundary** | When a synchronized new or pending IRQ is admitted at `FDEC` or `FETCH`, write the next-unexecuted PC to mepc, update machine trap state, redirect using mtvec, invalidate old BIU fetch work and remain in the boundary state. No ordinary instruction is accepted on that edge. |
| **Interrupt during an instruction** | Set or retain the pending bit and preserve the current schedule transition. An edge during APB wait neither ends the wait nor causes a second bus request. Service the pending interrupt at the next eligible boundary after successful retirement. The pending latch is shared logic, not a separate Core state. |
| **APB wait** | The commit-class state remains active while its memory instruction has no qualified `w_biu_done` event. This includes the issue and response interval. PC and destination writeback are held. The BIU owns stable APB pins until its last ACCESS edge. |
| **Normal retire** | A non-memory instruction retires at its final stage, or a memory instruction retires on a qualified successful BIU response. For a load, capture the matched response once. For a store, complete once without destination writeback. |
| **BIU error: halt** | A qualified error response moves the commit-class state to FAULT. Suppress normal retirement and load writeback, hold the faulting PC and assert o_fault. |

DEC-002 applies to every profile. Single-cycle uses the same sticky fault rule in the commit path. With registered BIU response-valid, the Core consumes the matched status on the handoff edge while external APB is IDLE. Reset takes priority and clears the halt, pending instruction/IRQ state and o_fault. The next fetch after reset release starts at PARA_RESET_VECTOR. An interrupt cannot resume a halted CPU.

<!-- FSM-DIAGRAM:core_2c -->
![Core 2 cycles: BIU fetch, trap and WFI wake](../figures/fsm/fsm_core_2c.svg)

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

*Figure 10-1. Core 2 cycles: BIU fetch, trap and WFI wake. Source: `../figures/fsm/fsm_core_2c.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:core_2c -->

<!-- FSM-DIAGRAM:core_3c -->
![Core 3 cycles: BIU fetch, trap and WFI wake](../figures/fsm/fsm_core_3c.svg)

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

*Figure 10-2. Core 3 cycles: BIU fetch, trap and WFI wake. Source: `../figures/fsm/fsm_core_3c.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:core_3c -->

<!-- FSM-DIAGRAM:core_4c -->
![Core 4 cycles: BIU fetch, trap and WFI wake](../figures/fsm/fsm_core_4c.svg)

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

*Figure 10-3. Core 4 cycles: BIU fetch, trap and WFI wake. Source: `../figures/fsm/fsm_core_4c.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:core_4c -->

<!-- FSM-DIAGRAM:irq_window -->
![Firmware-controlled nested IRQ admission window](../figures/fsm/fsm_irq_window.svg)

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

*Figure 10-6. Firmware-controlled nested IRQ admission window. Source: `../figures/fsm/fsm_irq_window.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:irq_window -->

#### WFI and nested window interactions

The selected multi-cycle profile instantiates one scheduler enum. Single-cycle uses park/fault flags without an execution phase enum. For all schedules, WFI retires before parking, leaving PC at its successor. A locally enabled pending request wakes the Core even if MIE is clear. Trap selection then follows standard machine eligibility, including MIE. A trap admitted at the previous fetch boundary preempts admission of the WFI instruction. A reset or matched external APB fault takes precedence over parking or ordinary retirement.

The IRQ-window view tracks the firmware-programmed thread or handler window. It is not a hidden context stack. Admission tests the source priority, MIE and mie, and configured depth. A request deferred at maximum depth remains raw-pending. Software saves and restores the machine trap context and reprograms the local window with MIE clear. MRET applies the architectural return semantics. The following admission rules apply to the pending sources independently of the Core execution schedule.

| Condition | Admission and state action |
|---|---|
| Raw pending, depth below PARA_IRQ_NEST_DEPTH, source priority above the active floor | Present candidate through platform mip. If mie and MIE permit admission at the Core boundary, select the highest ranked candidate and consume only its stored edge. |
| Equal/lower priority, or active depth at the configured limit | Keep raw pending and defer delivery. The window is restored under MIE clear before MRET. |
| WFI parked | A locally enabled pending candidate may wake with MIE clear. The next fetch boundary takes a trap only if standard eligibility permits it. |
| Error or reset | Synchronous reset clears the window and raw pending. While o_fault is high, interrupt entry is blocked. |

Refer to [nested waveform](../figures/WF-014.svg) and [depth-limit waveform](../figures/WF-015.svg).

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| WF-002 | MFN-01 | Representative operation | See TOP §10.3 | [TOP waveform](../figures/WF-002.svg) |

The TOP waveform set defines the shared interface corner cases and has the waveform sources.

## 9. Registers used

Machine CSRs are accessed by standard CSR instructions. The BIU-local firmware window controls delivery and is documented in the TOP CSR workbook.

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
