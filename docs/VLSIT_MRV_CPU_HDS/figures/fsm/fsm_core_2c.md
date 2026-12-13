# FSM: Core 2-cycle schedule (FDEC / XCOMMIT)

Initial state: `ENUM_ST_FDEC`

Reset entry: `i_rst_n` active-low.

![FSM: Core 2-cycle schedule (FDEC / XCOMMIT)](<fsm_core_2c.svg>)

Sources: [fsm_core_2c.drawio](<fsm_core_2c.drawio>) | [fsm_core_2c.json](<fsm_core_2c.json>) | [fsm_core_2c_layout_report.txt](<fsm_core_2c_layout_report.txt>)

## Global next-state overrides

- `G1`: `ANY STATE -> ENUM_ST_FDEC`; guard: `!i_rst_n`
  Synchronous at the rising edge; priority over all other actions.
- `G2`: `ACTIVE INSTRUCTION -> ENUM_ST_FDEC`; guard: `i_rst_n && w_sync_trap && !w_biu_fault`
  Take the synchronous machine trap without normal retire. Reset and matched APB fatal error retain priority.

## Transition and global state control mapping

| Kind | Label / effect | Boolean expression |
|---|---|---|
| Transition | IRQ or BIU fetch wait | `i_rst_n && (w_irq_take \|\| !w_biu_inst_valid)` |
| Transition | Instruction accepted | `i_rst_n && !w_irq_take && w_biu_inst_valid` |
| Transition | APB wait | `i_rst_n && w_mem && !w_biu_done` |
| Transition | Normal retire | `i_rst_n && (!w_mem \|\| (w_biu_done && !w_biu_err)) && !w_wfi_park && !w_sync_trap` |
| Transition | Hold fault | `i_rst_n` |
| Transition | BIU error: halt | `i_rst_n && reg_state == ENUM_ST_XCOMMIT && w_mem && w_biu_done && w_biu_err` |
| Transition | Retire WFI and park | `i_rst_n && w_is_wfi && !w_local_wake && !w_sync_trap` |
| Transition | Wait for wake | `i_rst_n && !w_local_wake` |
| Transition | Wake at next PC | `i_rst_n && w_local_wake` |
| Global control | G1: ANY STATE -> ENUM_ST_FDEC | `!i_rst_n` |
| Global control | G2: ACTIVE INSTRUCTION -> ENUM_ST_FDEC | `i_rst_n && w_sync_trap && !w_biu_fault` |
