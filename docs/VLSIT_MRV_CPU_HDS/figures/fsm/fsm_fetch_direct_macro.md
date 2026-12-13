# FSM: Direct fetch with synchronous ROM macro

Initial state: `ENUM_ST_IDLE`

Reset entry: `i_rst_n` active-low.

![FSM: Direct fetch with synchronous ROM macro](<fsm_fetch_direct_macro.svg>)

Sources: [fsm_fetch_direct_macro.drawio](<fsm_fetch_direct_macro.drawio>) | [fsm_fetch_direct_macro.json](<fsm_fetch_direct_macro.json>) | [fsm_fetch_direct_macro_layout_report.txt](<fsm_fetch_direct_macro_layout_report.txt>)

## Global next-state overrides

- `G1`: `ANY STATE -> ENUM_ST_IDLE`; guard: `!i_rst_n`
  Reset wins at the sampled rising edge. Clear the association and buffer. Reject a coincident macro word and suppress IRQ admission.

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

The transition geometry is identical to the original validated adapter FSM. On a coincident response and taken interrupt, the `Consume or drop` transition drains the old word with `i_flush=1`. With reset active the G1 override applies. See [HDS §10.3.1](../../VLSIT_MRV_CPU_HDS.md#1031-fetch-routing-and-coincident-response-events) for the timing and priority table.
