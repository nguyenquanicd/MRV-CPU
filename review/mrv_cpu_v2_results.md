# MRV-CPU implementation review v2

The three source trees compile independently. The new design uses HDS v0.8 and the implementation choices recorded in DEC-014. The legacy fixes keep the original CPU top interfaces and software profiles. The single-cycle core now holds a pending interrupt through APB waits and qualifies load writeback at completion. Both variants use the captured APB command through ACCESS and align JALR to a word address under the legacy contract.

## Regression

- Both historical variants passed their original instruction, Fibonacci and data sort benches. A separate directed bench passed delayed-load writeback, interrupt during APB wait, return and JALR alignment on both variants.
- The new testbench passed 12 cases in each of the 14 legal configurations. Cases include nested vectored interrupts, local timer and WFI wake, sticky PSLVERR halt, reset coincident with PREADY and macro data, and macro response discard when the interrupt is taken.
- Slang rejected the two S1 plus macro combinations and active multi-cycle counts of 1 and 5. Slang also elaborated the timer/IRQ parameter boundary combinations. Verilator RTL lint completed for the 14 legal profiles.
- The generated CSR block was verified against its manifest. The VLSIT style checker still reports deviations, including package/struct handling, HDS clock and reset port names, parameter forms and formatting. Its report is distinct from functional lint. A manual rule audit and production physical verification are pending.
- The Windows Icarus development executable intermittently failed during compilation. Failed compiles were retried or verified with the native Verilator backend. No simulation result from an unsuccessful compile was accepted.

Run `python scripts/regression.py --out build/regression --waves` to retain run logs and waveform files. See [the verification scope](../configurable_cpu/sim/dv_spec.md) for checks and coverage limits.

## Generic synthesis

Yosys with slang, `synth -flatten -noabc`, `abc -g simple`, `stat` and `ltp -noff`. Counts include CPU-local CSR, timer, interrupt and APB logic. The ROM image and physical macro are outside the measured netlist.

| Design | Generic cell count | Longest generic path, levels |
|---|---:|---:|
| Historical single-cycle, original `eea0028` | 5,142 | 84 |
| Historical single-cycle, reviewed | 5,164 | 85 |
| Historical multi-cycle, original `8a8eda6` | 5,235 | 71 |
| Historical multi-cycle, reviewed | 5,279 | 71 |
| Merged 16-register single-cycle reference `19ceee0` | 3,700 | 51 |
| Merged 16-register multi-cycle reference `19ceee0` | 3,806 | 32 |
| New S1, both fetch routes | 5,705–5,717 | 81 |
| New M2, all legal fetch options | 5,494–5,522 | 51–55 |
| New M3, all legal fetch options | 5,381–5,427 | 51–55 |
| New M4, all legal fetch options | 5,890–5,891 | 51 |

The grouped carry and post-capture local address decode reduced the new design's preliminary generic depth. The measured RTL remains above the HDS goals of 25 levels for the 16-register S1 target, 20 levels for multi-cycle, and 30% fewer CPU cells. The repository includes a functional implementation and regression baseline. Production ROM binding, SoC address and protection values, CDC/RDC constraints, and timing closure at 800 MHz require further work and target-library data.
