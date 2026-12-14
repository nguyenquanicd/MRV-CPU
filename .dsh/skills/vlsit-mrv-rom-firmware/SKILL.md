---
name: vlsit-mrv-rom-firmware
description: Build size-optimized RISC-V ROM assembly for MRV-CPU. Use when the user needs boot or interrupt firmware, a ROM software flowchart, a GNU RISC-V build, or validated RTL or macro-model HEX images.
compatibility: MRV-CPU repository, Python 3.8 or later, and GNU RISC-V bare-metal GCC and binutils. Windows PowerShell or POSIX shell.
---

# MRV-CPU ROM firmware

Reply in the user's language. [rule.md](rule.md) overrides this document and the references.

## Workflow

1. Read [the rules](rule.md). If the user has not explicitly selected the CPU, ask **Which CPU variant should the ROM target, `single_cycle`, `multi_cycle` or `configurable_cpu`?** or translate the question into their language. Wait for their answer before analyzing firmware requirements, writing the spec or running firmware tools. A selected variant carries forward for that image.
2. Read [CPU profiles](reference/vlsit_mrv_cpu_profiles.md) and the selected implementation's RTL and specification. Confirm the actual ROM window, reset/vector addresses, and SoC MMIO map and sequence. For `configurable_cpu`, ask for the schedule, fetch route or ROM kind only if the missing value affects this image or its verification.
3. Write the ROM Software Specification using [the template](reference/vlsit_rom_software_spec.md.tpl) before writing assembly. Include the boot sequence, Mermaid flowchart, IRQ behavior, fault/timeout behavior, and size budget or criterion. Resolve missing safety-critical sequencing and register values with the user.
4. Write RV32 assembly and minimize linked executable bytes within timing and behavior requirements. Measure any size improvement against a compatible linked baseline when available.
5. Locate Python via `scripts/vlsit_find_python.ps1` (PowerShell) or `scripts/vlsit_find_python.sh` (POSIX shell). Use the reported Python and the installed GNU bare-metal toolchain. Run `scripts/vlsit_mrv_rom_firmware.py build --help` for the argument contract. Build into a new output directory and use the manifest to review bytes, address bounds, vector placement and HEX mappings.
6. Verify the spec's normal power/clock/reset sequence and each applicable timeout, IRQ and fault path in the selected integration when available. If a vendor ROM input is required, obtain its format and compiler instructions and verify that decoding its output recovers the approved words. Record unverified behavior separately from static checks.
7. Verify each rule by ID. Deliver the spec, assembly, linked ELF and map, disassembly, binary, manifest and requested HEX images. Report absolute vectors, linked code bytes, binary span and configured ROM depth.

## Scripts

| Script | Use |
|---|---|
| `scripts/vlsit_find_python.ps1`, `scripts/vlsit_find_python.sh` | Find a working Python runtime. |
| `scripts/vlsit_mrv_rom_firmware.py` | Assemble, link, validate instruction words, and emit ROM images. |
| `scripts/vlsit_mrv_rom_firmware_test.py` | Run host-side encoding, address, and packaging checks after changing the builder. |
