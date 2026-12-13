# FSM: APB4 three-phase controller with registered response-valid handoff

Initial state: `ENUM_ST_IDLE`

Reset entry: `i_rst_n` active-low.

![FSM: APB4 three-phase controller with registered response-valid handoff](<fsm_apb4_biu.svg>)

Sources: [fsm_apb4_biu.drawio](<fsm_apb4_biu.drawio>) | [fsm_apb4_biu.json](<fsm_apb4_biu.json>) | [fsm_apb4_biu_layout_report.txt](<fsm_apb4_biu_layout_report.txt>)

## Global next-state overrides

- `G1`: `ANY STATE -> ENUM_ST_IDLE`; guard: `!i_rst_n`
  Reset clears APB control and response-valid. In IDLE a pending response blocks new command admission until consumed.

## Transition and global state control mapping

| Kind | Label / effect | Boolean expression |
|---|---|---|
| Transition | No new command | `i_rst_n && !w_cmd_accept` |
| Transition | Command accepted | `i_rst_n && !reg_rsp_pending && w_cmd_accept` |
| Transition | Begin access | `i_rst_n` |
| Transition | APB wait | `i_rst_n && !i_pready` |
| Transition | Capture response | `i_rst_n && i_pready` |
| Global control | G1: ANY STATE -> ENUM_ST_IDLE | `!i_rst_n` |
