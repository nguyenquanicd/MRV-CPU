# MRV-CPU

Mini RV32I CPU project with RTL, simulation, lint, generic synthesis, and ROM build flows.

## Setup
```bash
# from repo root
source source_me.sh
# or:
export MRV_CPU_HOME=$(pwd)
```

## Repository Layout
- `docs/` : design/spec documentation and diagrams
- `lint/` : lint flows
- `rtl/` : CPU RTL sources
- `sim/` : simulation flows and tests
- `synth/` : generic synthesis and logic depth reporting
- `utils/` : helper scripts



## Control firmware profiles

The default core implements 32 register addresses and enables the immediate bit operations. Use `PARA_COMPACT_REGS=1` for the 16-register profile and build the ROM with `--march rv32e_zbs --mabi ilp32e`. Use `PARA_BIT_IMM=0` and omit `_zbs` in the ISA string to remove the bit-operation hardware. The [CPU specification](docs/MRV-CPU-SPEC.md) describes the exact instruction subset and always-on integration requirements.

## Select instruction timing

Set `PARA_MULTI_CYCLE` on `m_vlsit_mrv_cpu` when elaborating the design. Both modes use the same CPU, ISA, ROM image, and APB ports.

| Parameter | Mode | Cycles per non-memory instruction | Critical path, 32 registers | Critical path, 16 registers |
|---|---|---:|---:|---:|
| `1'b0` (default) | Single-cycle | 1 | 54 logic levels | 51 logic levels |
| `1'b1` | Multi-cycle | 4 | 32 logic levels | 32 logic levels |

Single-cycle gives lower instruction latency in clock cycles. Multi-cycle splits fetch, decode, execute, and completion across clock edges to shorten the combinational path per cycle. The table comes from identical generic Yosys/ABC mapping settings with immediate bit operations enabled. Clock-period and throughput decisions in ns require timing analysis against the target library, ROM, and APB interface. See the [timing comparison](docs/timing-modes.md) for cell counts, path endpoints, and reproduction commands.
