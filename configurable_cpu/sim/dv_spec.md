# Configurable MRV-CPU verification

The device under test is `m_vlsit_mrv_cpu`. The bench drives a combinational or sampled ROM image, an APB endpoint with two ACCESS wait cycles, and asynchronous interrupt edges. The APB monitor checks setup/access sequencing, transfer stability, word strobes and data attributes. The test program observes architectural registers, memory contents, retirement cycles, trap state and sticky fault. The simulation drives actual ports. The bench observes internal state read-only to diagnose precise events.

```mermaid
flowchart LR
    rom[ROM model] <-->|Request, address, word| cpu[MRV-CPU]
    cpu <-->|APB4 command and response| bfm[APB endpoint]
    cpu --> checks[Cycle, trap and retirement checks]
    stimulus[Reset and IRQ stimulus] --> cpu
```

| Cases | HDS coverage | Executable checks |
|---|---|---|
| T01–T02 | REQ-FUNC-001, REQ-ROM-001, REQ-ISA-001, REQ-APB-001/002 | Boot PC, consecutive retirement cycles, result registers, branch and link behavior, CSR read/modify/write, word write/read and ordered external transfer count |
| T03 | REQ-APB-003, REQ-FAULT-001 | Matched error, sticky fault, faulting PC, no younger APB command or interrupt admission, reset recovery |
| T04–T07 | REQ-ISA-001, REQ-ROM-001 | No side effects on illegal register, misaligned control target, invalid local register write and fetch outside ROM. Verify cause, epc and trap value. |
| T08–T09 | REQ-INT-001/002, REQ-TMR-001 | Timer mask, divider, WFI wake, cancel, two interrupt levels, vectored entry, window state, both returns, final PC and no APB traffic for local CSR access |
| T10–T12 | REQ-ROM-002, REQ-FETCH-001, REQ-RESET-001 | Reset at macro response, reset with PREADY and PSLVERR, accepted IRQ coincident with a macro response, discard and forward progress |
| T13–T14 | REQ-FUNC-001, REQ-INT-001 | Full-width arithmetic carry and wrap, reuse of the operand read port by branch and store, and a vectored interrupt whose address crosses an upper-address carry boundary |

Run `python scripts/regression.py --out <output-directory> --waves` from the repository root. The suite builds all 14 legal schedule/route/ROM combinations. Separate elaboration cases require rejection of both S1+macro configurations and invalid multi-cycle counts. The legacy tests and directed hazard bench run against their own filelists. Output directory paths are listed by test label. A simulator or elaboration failure fails the run. The bench uses deterministic programs and edge offsets, so there is no random seed to reproduce.

Waveforms are per configuration. The HDS collision diagrams are reference edge relationships. The simulation checks retirement, request cancellation and reset priority directly. No formal coverage closure, per-case fault injection or named engineering sign-off is claimed. Clock-domain crossing (CDC) verification of physical input pulse requirements and metastability is outside the functional regression.
