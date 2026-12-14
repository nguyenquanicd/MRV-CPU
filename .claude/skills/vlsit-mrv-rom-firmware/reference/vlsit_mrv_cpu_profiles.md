# MRV-CPU firmware profiles

Select exactly one profile per image. The paths below are relative to the MRV-CPU root.

| Profile | Supported instructions | Registers | IRQ and ROM |
|---|---|---|---|
| `single_cycle`, `multi_cycle` | ADD, SUB, AND, OR, ADDI, ANDI, ORI, LW, SW, JAL, JALR, BEQ, LUI | x0?x31 | Fixed external IRQ vector, return via `jalr x0, 0(x1)`. The supplied ROM wrappers are combinational. |
| `configurable_cpu` | LUI, ADDI, LW, SW, BEQ, BNE, JAL, JALR, BSETI, BCLRI, BEXTI, CSRRW, CSRRS, CSRRC, MRET, WFI | x0?x15 | Machine IRQ CSRs, configurable nesting and internal timer. S1 uses combinational ROM. M2?M4 use combinational or synchronous macro ROM, direct or through BIU. All code uses the selected fetch path. |

Review `single_cycle/docs/MRV-CPU-SPEC.md`, `multi_cycle/docs/MRV-CPU-SPEC.md`, `docs/MRV-CPU-OVERALL-SPEC.md`, and the configurable HDS under `docs/VLSIT_MRV_CPU_HDS/`. Confirm vector addresses and address decoding in the elaborated integration. For legacy IRQ code, save x1 before a subroutine call if the handler needs it to return. Use word-aligned JALR targets in every variant. For configurable IRQ code, allocate handler context before enabling nesting and document the CSR access and interrupt acknowledgement order. Software must use the configured timer width and actual register map. An APB `PSLVERR` halts `configurable_cpu` until reset.

## Shrink and check the image

Reuse MMIO base registers and signed 12-bit offsets. Reuse constants or synthesize them with supported operations. Consider fall-through paths, shared tails, and small subroutines when they reduce measured bytes within the latency requirement. Use the configurable immediate bit operations where their effects match the peripheral's documented access semantics. Delay and poll loops need bounds based on available timer or cycle sources, including APB wait behavior. Establish available storage before relying on a stack. All profiles use fixed 32-bit instructions and little-endian binaries. Review pseudo-op expansion after linking. For example, `la` or `call` can introduce unsupported AUIPC.

Define the global reset symbol `_start` in `.text.start` and put the IRQ/trap entry in `.vectors` (or the legacy `.interrupt` section). Place remaining executable routines in `.text.*`. The assembler accepts named registers and the builder checks their encoded register numbers and CSR addresses. Keep initializers and embedded data outside the executable image. Use `--max-code-bytes` when the user sets a code budget. Provide a GNU RISC-V prefix through `--prefix` if it differs from `riscv64-unknown-elf-`.

## Map the image into ROM

The linker uses the supplied byte addresses. `rom.bin` begins at the first executable section, recorded in the manifest, with zero byte fill between executable sections. `imem.hex` is a sparse `$readmemh` image using 32-bit word addresses relative to ROM base. Configurable's simulation model uses `(addr - PARA_BASE) >> 2`. Initialize unused words to zero, then load with `$readmemh(path, rom.words)` using the integration's instance path. Legacy `sim/lib/imem.sv` selects address bits from the byte address and reads `imem.hex` in the simulator's working directory. For that loader choose an actual power-of-two depth and a base aligned to that depth so the low address bits match the relative image indices. A conflicting vector and ROM window needs an integration change or an explicit compatible map.

Use `--rom macro --schedule N` with configurable M2?M4 to also emit `rom-macro-model.hex`, a dense zero-filled image of the configured word depth for the synchronous model. The selected fetch route uses the same image layout for the shipped configurable model. Zero words reserved for gaps are outside the verified executable sections. Confirm dynamic targets and fall-through reach only defined code. Production macro inputs depend on the selected vendor and require its format, depth, bit ordering and compiler rules.
