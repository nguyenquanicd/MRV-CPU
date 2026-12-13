# FSM: Nested interrupt admission window

Initial state: `ENUM_ST_IRQ_THREAD`

Reset entry: `i_rst_n` active-low.

![FSM: Nested interrupt admission window](<fsm_irq_window.svg>)

Sources: [fsm_irq_window.drawio](<fsm_irq_window.drawio>) | [fsm_irq_window.json](<fsm_irq_window.json>) | [fsm_irq_window_layout_report.txt](<fsm_irq_window_layout_report.txt>)

## Global next-state overrides

- `G1`: `ANY STATE -> ENUM_ST_IRQ_THREAD`; guard: `!i_rst_n`
  Clear the window, raw pending bits and synchronizer state.

## Transition and global state control mapping

| Kind | Label / effect | Boolean expression |
|---|---|---|
| Transition | Thread window unchanged | `i_rst_n && !w_window_write_nonzero` |
| Transition | Open handler window | `i_rst_n && w_window_write_nonzero` |
| Transition | Hold or update handler window | `i_rst_n && !w_window_write_zero` |
| Transition | Restore thread window | `i_rst_n && w_window_write_zero` |
| Global control | G1: ANY STATE -> ENUM_ST_IRQ_THREAD | `!i_rst_n` |
