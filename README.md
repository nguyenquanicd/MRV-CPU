# MRV-CPU

MRV-CPU is a minimal 32-bit control CPU for ROM-based power, clock and reset sequencing at chip startup and during operation. Firmware configures SoC control registers through APB. The configurable variant adds an internal timer for delay and timeout routines, programmable interrupt nesting, and a 16-instruction RISC-V subset tailored to compact control firmware.

## Variants, latency and size

| Variant | Instruction ROM | Non-memory cycles | External `LW`/`SW` cycles, zero wait | Generic cells / logic levels |
|---|---|---:|---:|---:|
| [single_cycle](single_cycle/) | Combinational | 1 | 4 | 5,164 / 85 |
| [multi_cycle](multi_cycle/) | Combinational | 4 | 7 | 5,279 / 71 |
| [configurable_cpu](configurable_cpu/) S1 | Combinational | 1 | 4 | 5,295 / 30 |
| Configurable M2 | Combinational / macro | 2 / 3 | 5 / 6 | 4,895 / 29 · 4,899 / 28 |
| Configurable M3 | Combinational / macro | 3 / 4 | 6 / 7 | 4,978 / 25 · 4,979 / 25 |
| Configurable M4 | Combinational / macro | 4 / 5 | 7 / 8 | 5,141 / 21 · 5,144 / 21 |

Each APB wait edge adds one cycle. Configurable builds have the same cycle counts and generic synthesis results for direct ROM and BIU instruction fetch. ROM macro timing adds one fetch cycle and is supported in M2–M4. Every instruction, including interrupt handlers, uses the selected ROM path.

The [overall specification](docs/MRV-CPU-OVERALL-SPEC.md) gives the cycle count for each instruction, local timer/IRQ register accesses, exception entry, IRQ entry and return, and external APB fault halt. The [configurable implementation HDS](docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md) provides the interface, FSM and waveform details.

The variants share the top module name `m_vlsit_mrv_cpu` and have independent filelists. Elaborate one variant per build. The reviewed historical cores derive from `eea0028` and `8a8eda6`. Measurements for the earlier merged reference at `19ceee0` are in [timing-modes.md](docs/timing-modes.md).

## ROM firmware skill

Use `vlsit-mrv-rom-firmware` to design compact RISC-V assembly for MRV-CPU power, clock and reset sequencing. The skill asks which CPU to target before starting if the request leaves it unspecified. It writes a ROM Software Specification with a flowchart, then assembles and links the firmware with a bare-metal GNU RISC-V toolchain. The builder checks every linked instruction, register operands, ROM bounds and vector placement against the chosen CPU profile.

The build produces an ELF, map, disassembly, binary, RTL `imem.hex`, and a manifest that records executable size, binary span and ROM depth. Configurable M2–M4 can also emit a dense `rom-macro-model.hex` for the synchronous model. Production macro export requires the chosen vendor's compiler format.

- [Codex skill](.agents/skills/vlsit-mrv-rom-firmware/SKILL.md)
- [Claude skill](.claude/skills/vlsit-mrv-rom-firmware/SKILL.md)
- [DSH skill](.dsh/skills/vlsit-mrv-rom-firmware/SKILL.md)
- [CPU profiles and ROM image layout](.agents/skills/vlsit-mrv-rom-firmware/reference/vlsit_mrv_cpu_profiles.md)

## Regression

Use Python 3, Icarus Verilog and slang. The runner can use the native Verilator backend and a C++20 compiler as an alternative. Add tools to PATH or pass the OSS CAD Suite `bin` directory with `--tool-bin`.

```sh
python scripts/regression.py --out build/regression
python scripts/regression.py --suite legacy
python scripts/regression.py --suite hds --waves --out build/hds-waves
```

Enter a historical variant directory before sourcing its own `source_me.sh` or using its original Makefiles. For the new design, use `configurable_cpu/filelist.f` with `configurable_cpu/` as the working directory.

## Generic synthesis

```sh
python scripts/measure.py --out build/metrics
```

The synthesis script requires Yosys, its slang frontend and ABC. Generic cell counts include combinational and sequential logic in the CPU and exclude instruction ROM storage and APB peripherals. They express mapped cell count, with physical area and NAND2 gate equivalents still to be measured. M2 has the fewest multi-cycle instruction cycles and the lowest measured cell count. M4 has the shallowest measured multi-cycle path at 21 levels. The 25-level S1, 20-level multi-cycle and 30% cell-reduction targets remain open. The [M2 synthesis rerun](docs/M2-SYNTHESIS-REPORT.md) records all four M2 configurations at `0c87529`. The 800 MHz target requires integrated static timing analysis at 1.25 ns. See the [ASIC sign-off input checklist](docs/ASIC-800MHZ-SIGNOFF-INPUTS.md).
