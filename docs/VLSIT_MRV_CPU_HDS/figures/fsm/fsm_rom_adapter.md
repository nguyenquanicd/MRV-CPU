# FSM: BIU instruction lane, synchronous ROM response association

Initial state: `ENUM_ST_IDLE`

Reset entry: `i_rst_n` active-low.

![FSM: BIU instruction lane, synchronous ROM response association](<fsm_rom_adapter.svg>)

Sources: [fsm_rom_adapter.drawio](<fsm_rom_adapter.drawio>) | [fsm_rom_adapter.json](<fsm_rom_adapter.json>) | [fsm_rom_adapter_layout_report.txt](<fsm_rom_adapter_layout_report.txt>)

## Global next-state overrides

- `G1`: `ANY STATE -> ENUM_ST_IDLE`; guard: `!i_rst_n`
  Synchronous at the rising edge; priority over all other actions.

## Transition and global state control mapping

| Kind | Label / effect | Boolean expression |
|---|---|---|
| Transition | No fetch | `i_rst_n && !w_req_accept` |
| Transition | Request accepted | `i_rst_n && w_req_accept` |
| Transition | Await macro | `i_rst_n && !w_macro_rsp` |
| Transition | Buffer response | `i_rst_n && w_macro_rsp && !w_discard && !i_flush && !w_inst_take` |
| Transition | Consume or drop | `i_rst_n && w_macro_rsp && (w_discard \|\| i_flush \|\| w_inst_take)` |
| Transition | Core wait | `i_rst_n && !i_flush && !w_inst_take` |
| Transition | Consume or flush | `i_rst_n && (w_inst_take \|\| i_flush)` |
| Global control | G1: ANY STATE -> ENUM_ST_IDLE | `!i_rst_n` |
