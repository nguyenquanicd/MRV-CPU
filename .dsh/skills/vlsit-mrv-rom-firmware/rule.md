# Rules

This file overrides SKILL.md and the references. Each rule has a permanent ID.

### R-001 Report verified results
MUST identify which checks ran and which remain unverified.
- Why: binary validation and SoC behavior simulation answer different questions.
- Check: compare the final report with build artifacts and simulation output.

### R-002 Protect existing files
MUST obtain user approval before replacing an existing ROM image or editing its RTL loader.
- Why: the current image may be the integration baseline.
- Check: build in a new output directory and inspect the integration diff.

### R-003 Select the target CPU first
MUST ask which of the three CPU variants to use and wait for an answer before firmware work whenever the user has not already specified the target.
- Why: the register file, ISA, and exception behavior differ across variants.
- Check: identify the user's chosen profile before analysis, specification, coding, or build.

### R-004 Establish the ROM contract before assembly
MUST write the ROM Software Specification with a flowchart, verified address and MMIO inputs, IRQ and fault behavior, and a code-size criterion before writing firmware.
- Why: startup firmware needs explicit dependencies and bounded behavior.
- Check: reconcile the spec with the selected RTL and SoC integration inputs.

### R-005 Validate the linked instruction stream
MUST run the builder's word-level ISA, operand, and bounds checks for the selected CPU before deploying any image.
- Why: pseudo-ops, link transforms and raw words can emit unsupported instructions.
- Check: build successfully and review the per-instruction counts and the checked ROM layout.

### R-006 Measure code size after linking
MUST report executable bytes, raw binary span, and ROM depth separately for each image.
- Why: vector placement can create padding that obscures code-size improvements.
- Check: compare the manifest with the linker map and applicable user budget.

### R-007 Verify the receiving ROM format
MUST match the HEX word indexing and depth to the receiving ROM and verify a vendor format against supplied compiler documentation before claiming a production macro image.
- Why: a simulation initializer and a fabrication compiler can consume different layouts.
- Check: compare emitted addresses and words with the loader and compare any vendor output with the approved image.
