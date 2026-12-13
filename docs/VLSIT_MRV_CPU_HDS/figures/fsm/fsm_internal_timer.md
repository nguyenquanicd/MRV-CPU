# FSM: Internal one-shot timer

Initial state: `ENUM_ST_TMR_IDLE`

Reset entry: `i_rst_n` active-low.

![FSM: Internal one-shot timer](<fsm_internal_timer.svg>)

Sources: [fsm_internal_timer.drawio](<fsm_internal_timer.drawio>) | [fsm_internal_timer.json](<fsm_internal_timer.json>) | [fsm_internal_timer_layout_report.txt](<fsm_internal_timer_layout_report.txt>)

## Global next-state overrides

- `G1`: `ANY STATE -> ENUM_ST_TMR_IDLE`; guard: `!i_rst_n`
  Clear divider, count and expiry.
- `G2`: `ANY STATE -> ENUM_ST_TMR_COUNT`; guard: `i_rst_n && w_timer_write && w_ticks_nonzero`
  Load count and restart divider before applying a tick.
- `G3`: `ANY STATE -> ENUM_ST_TMR_IDLE`; guard: `i_rst_n && w_timer_write && !w_ticks_nonzero`
  Cancel and clear expiry before applying a tick.

## Transition and global state control mapping

| Kind | Label / effect | Boolean expression |
|---|---|---|
| Transition | Disarmed | `i_rst_n && !w_timer_write` |
| Transition | Count or hold | `i_rst_n && !w_timer_write && !(w_tick && w_count_is_one)` |
| Transition | Last prescaled tick | `i_rst_n && !w_timer_write && w_tick && w_count_is_one` |
| Transition | Expiry held | `i_rst_n && !w_timer_write` |
| Global control | G1: ANY STATE -> ENUM_ST_TMR_IDLE | `!i_rst_n` |
| Global control | G2: ANY STATE -> ENUM_ST_TMR_COUNT | `i_rst_n && w_timer_write && w_ticks_nonzero` |
| Global control | G3: ANY STATE -> ENUM_ST_TMR_IDLE | `i_rst_n && w_timer_write && !w_ticks_nonzero` |
