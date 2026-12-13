# MRV-CPU

Three independently buildable CPU variants for comparison and integration.

| Directory | Design | Source |
|---|---|---|
| [single_cycle](single_cycle/) | Historical single-cycle design with reviewed APB, interrupt and JALR fixes | `eea0028` |
| [multi_cycle](multi_cycle/) | Historical four-stage design with reviewed APB and JALR fixes | `8a8eda6` |
| [configurable_cpu](configurable_cpu/) | New single-core configurable design with ROM-only fetch, APB4, nested interrupts and internal timer | [HDS v0.8](docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md) |

The variants share the top module name `m_vlsit_mrv_cpu` and have independent filelists. Elaborate one variant per build. The older merged implementation is available in Git at `19ceee0`; its generic measurements are recorded in [timing-modes.md](docs/timing-modes.md).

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

The synthesis script requires Yosys, its slang frontend and ABC. It reports technology-independent generic cell counts and topological depth under matching options. The 800 MHz product target requires post-integration static timing analysis with the actual SoC constraints, characterized ROM and target libraries.
