## Test to function matrix

Order: combined tests first, the test with the most functions first (R-246).

| Order | Test | Kind | Test type | Priority | Functions exercised | Count | Interaction checked | Requirements |
|---:|---|---|---|---|---|---:|---|---|
| 1 | control_flow | combined | combined | high | REQ-ROM-001; REQ-ISA-001; REQ-FUNC-001; REQ-APB-001; REQ-INT-001 | 5 | Boot sequence crosses ROM, arithmetic, aligned control and APB4 with IRQ admission after retirement. | REQ-ROM-001; REQ-ISA-001; REQ-FUNC-001; REQ-APB-001; REQ-INT-001 |
| 2 | reset_collision | combined | combined | high | REQ-RESET-001; REQ-ROM-002; REQ-APB-002; REQ-FAULT-001; REQ-INT-001 | 5 | Reset crosses ROM response, external completion and pending IRQ; no younger side effects survive reset. | REQ-RESET-001; REQ-ROM-002; REQ-APB-002; REQ-FAULT-001; REQ-INT-001 |
| 3 | macro_irq | combined | combined | high | REQ-FETCH-001; REQ-ROM-002; REQ-INT-001; REQ-VER-001 | 4 | A live macro response and eligible IRQ contend for the next instruction slot. | REQ-FETCH-001; REQ-ROM-002; REQ-INT-001; REQ-VER-001 |
| 4 | reference_equivalence | combined | combined | high | REQ-ISA-001; REQ-FUNC-001; REQ-VER-001; REQ-FETCH-001 | 4 | The same ROM workload crosses data, fetch paths, machine state and timing under distinct schedules. | REQ-ISA-001; REQ-FUNC-001; REQ-VER-001; REQ-FETCH-001 |
| 5 | isa_faults | combined | fault_injection | high | REQ-ISA-001; REQ-APB-001; REQ-ROM-001 | 3 | Instruction legality, branch outcomes, load/store and machine CSRs share architectural state. | REQ-ISA-001; REQ-APB-001; REQ-ROM-001 |
| 6 | legal_bus_fuzz | combined | constrained_random | high | REQ-APB-001; REQ-APB-002; REQ-FUNC-001 | 3 | Legal APB wait-length sweep and consecutive reads/writes stress completion order and register values. | REQ-APB-001; REQ-APB-002; REQ-FUNC-001 |
| 7 | timer_wfi | combined | combined | high | REQ-TMR-001; REQ-ISA-001; REQ-APB-001 | 3 | Timer drives local MMIO, wake and optional interrupt without external APB traffic. | REQ-TMR-001; REQ-ISA-001; REQ-APB-001 |
| 8 | configuration | combined | directed | high | REQ-PARAM-001; REQ-ROM-001 | 2 | Configuration and bring-up states expose incorrect elaboration or integration mapping. | REQ-PARAM-001; REQ-ROM-001 |
| 9 | error_halt | combined | fault_injection | high | REQ-APB-003; REQ-FAULT-001 | 2 | PSLVERR during a stalled load competes with IRQ, fault and reset. | REQ-APB-003; REQ-FAULT-001 |
| 10 | nested_irq | combined | combined | high | REQ-INT-002; REQ-INT-001 | 2 | Nested vectors share trap context and software admission window. | REQ-INT-002; REQ-INT-001 |

## Function to test matrix

| Function | Combined tests | Single-function tests | Status |
|---|---|---|---|
| REQ-PARAM-001 | configuration | - | combined covered |
| REQ-ROM-001 | control_flow; isa_faults; configuration | - | combined covered |
| REQ-ISA-001 | control_flow; timer_wfi; isa_faults; reference_equivalence | - | combined covered |
| REQ-FUNC-001 | control_flow; legal_bus_fuzz; reference_equivalence | - | combined covered |
| REQ-APB-001 | control_flow; timer_wfi; isa_faults; legal_bus_fuzz | - | combined covered |
| REQ-INT-001 | control_flow; reset_collision; macro_irq; nested_irq | - | combined covered |
| REQ-RESET-001 | reset_collision | - | combined covered |
| REQ-ROM-002 | reset_collision; macro_irq | - | combined covered |
| REQ-APB-002 | reset_collision; legal_bus_fuzz | - | combined covered |
| REQ-FAULT-001 | reset_collision; error_halt | - | combined covered |
| REQ-APB-003 | error_halt | - | combined covered |
| REQ-FETCH-001 | macro_irq; reference_equivalence | - | combined covered |
| REQ-VER-001 | macro_irq; reference_equivalence | - | combined covered |
| REQ-INT-002 | nested_irq | - | combined covered |
| REQ-TMR-001 | timer_wfi | - | combined covered |
