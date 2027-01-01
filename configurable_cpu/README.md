# Configurable MRV-CPU

This variant implements [HDS v0.9](../docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md). The production [filelist](filelist.f) has three sources. Run it from this directory and build one variant at a time.

| RTL file | Role |
|---|---|
| [m_vlsit_mrv_cpu.sv](rtl/m_vlsit_mrv_cpu.sv) | CPU, ROM route, APB4 requester and timer |
| [m_vlsit_csr_mrv_cpu.sv](rtl/csr/m_vlsit_csr_mrv_cpu.sv) | Generated same-clock CSR |
| [m_vlsit_tie.sv](rtl/m_vlsit_tie.sv) | Constant wrapper for the version and CSR controls |

Connect `i_clk_core`, `i_rst_n_core` and `i_int_ext` at the CPU boundary. APB4 pins use `i_apb_*` and `o_apb_*` prefixes. `o_sts_fault` is the sticky APB fault indication. The historical variants retain their original ports.

| CPU schedule | Combinational ROM fetch / retirement | Macro ROM fetch / retirement |
|---|---|---|
| S1 | 1 / 1 | Illegal |
| M2 | 1 / 2 | 2 / 3 |
| M3 | 1 / 3 | 2 / 4 |
| M4 | 1 / 4 | 2 / 5 |

The table counts clock cycles from a demand request, under §13.4 conditions, for a non-memory instruction. `PARA_FETCH_VIA_BIU` selects one physical route at elaboration. The BIU remains the APB4 data requester on either route. `o_imem_addr` is a byte address. A storage wrapper converts it to a word index using the configured ROM base.

M2 reads rs1 during fetch/decode and rs2 during execute. M3 and M4 read rs1 when the ROM response is accepted and rs2 during decode. M4 resolves branch equality from the captured byte comparisons in its existing commit stage.

Set `PARA_ROM_BASE`, `PARA_ROM_BYTES`, reset/trap vectors, `PARA_LOCAL_BASE` and `PARA_APB_PPROT` for the SoC. The RTL defaults are reference integration values. Both reset and initial trap vectors must be word-aligned and inside the configured ROM window. The local CSR aperture occupies 16 aligned bytes. An unmapped aligned instruction fetch enters machine trap cause 1 with the faulting PC in `mtval`. External APB error completion asserts `o_sts_fault` and halts until sampled reset.

The synchronous test model returns one qualified word after capturing the request edge. Production ROM binding requires the selected compiler model and characterized timing views. The internal CSR comes from the HDS workbook, with version 1.0. The timer and IRQ window are reached through a private local transfer. The generated CSR reset is driven from a sampled CPU reset. The technology-neutral version ties require mapping to the target library during physical implementation.

See the [overall specification](../docs/MRV-CPU-OVERALL-SPEC.md) for per-instruction, exception and interrupt cycle counts and generic cell/depth measurements. The [verification specification](sim/dv_spec.md) gives the test matrix and evidence boundaries.
