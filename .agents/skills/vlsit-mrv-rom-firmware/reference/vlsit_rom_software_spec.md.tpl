# ROM Software Specification

Record the requirement source and the revision of the selected CPU and SoC map.

| Input | Value / evidence |
|---|---|
| User-selected CPU variant | <variant> |
| Schedule, ROM kind and fetch route | <actual configuration> |
| ROM base, depth, reset entry, trap entry | <byte addresses and byte depth> |
| MMIO / timer / IRQ map and reset values | <integration source revision> |
| Code-size goal and boot latency budget | <bytes and applicable cycle/time budget> |

## Boot operations

| Requirement | Prerequisite | Register and write mask | Completion condition | Timeout / failure action |
|---|---|---|---|---|
| <ID> | <power, clock or reset state> | <address, field, access type, polarity> | <status / timing> | <safe action> |

## Control flow

Adapt this diagram to the selected profile and enumerate omissions as part of the design.

```mermaid
flowchart TD
    POR[Power-on reset] --> Init[Initialize CPU context]
    Init --> Request[Apply the next power, clock or reset operation]
    Request --> Poll[Poll completion or observe required delay]
    Poll --> Outcome{Operation complete?}
    Outcome -- Yes --> More{More operations?}
    Outcome -- No --> Timeout{Budget expired?}
    Timeout -- No --> Poll
    Timeout -- Yes --> Safe[Hold safe state and record failure]
    More -- Yes --> Request
    More -- No --> Run[Enable applicable interrupts and enter service]
    Run --> IRQ[Interrupt entry]
    IRQ --> Handler[Save context, acknowledge and service]
    Handler --> Return[Restore context and return]
    Return --> Run
```

## Interrupts, exceptions and validation

List IRQ sources, priorities, enable/acknowledge order, context storage, supported nesting and return behavior. Describe IRQs during the boot flow, illegal instruction handling, applicable APB fault behavior, and reset recovery. Define the timeout source, worst-case waits, and final outputs at success and failure.

Define scenarios for POR, each relevant power/clock/reset transition, ready, timeout, IRQ return and nesting where applicable, and bus failure. Record executable bytes, raw image span, ROM depth, RTL-loader checks, and production macro checks where applicable.
