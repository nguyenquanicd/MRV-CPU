# Configurable MRV-CPU

This variant was written from [HDS v0.8](../docs/VLSIT_MRV_CPU_HDS/VLSIT_MRV_CPU_HDS.md). The top module is `m_vlsit_mrv_cpu`. Use [filelist.f](filelist.f) from this directory. Build one variant at a time.

| CPU schedule | Combinational ROM fetch / retirement | Macro ROM fetch / retirement |
|---|---|---|
| S1 | 1 / 1 | Illegal |
| M2 | 1 / 2 | 2 / 3 |
| M3 | 1 / 3 | 2 / 4 |
| M4 | 1 / 4 | 2 / 5 |

The table counts clock cycles from a demand request, under §13.4 conditions, for a non-memory instruction. `PARA_FETCH_VIA_BIU` selects one physical route at elaboration. The BIU remains the APB4 data requester on either route. `o_imem_addr` is a byte address. A storage wrapper converts it to a word index using the configured ROM base.

Set `PARA_ROM_BASE`, `PARA_ROM_BYTES`, reset/trap vectors, `PARA_LOCAL_BASE` and `PARA_APB_PPROT` for the SoC. The RTL defaults are reference integration values. The local CSR aperture occupies 16 aligned bytes. An unmapped aligned instruction fetch enters machine trap cause 1 with the faulting PC in `mtval`. External APB error completion asserts `o_fault` and halts until sampled reset.

The synchronous test model returns one qualified word after capturing the request edge. Production ROM binding requires the selected compiler model and characterized timing views. The internal CSR comes from the HDS workbook, with version 1.0. The timer and IRQ window are reached through a private local transfer. The generated CSR reset is driven from a sampled CPU reset. The technology-neutral version ties require mapping to the target library during physical implementation.

See the [verification specification](sim/dv_spec.md) for the test matrix and evidence boundaries.
