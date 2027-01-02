# MRV-CPU M2 synthesis rerun

Measured GitHub `main` at `0c8752981d406adfbe1819caadf64a683a816d7e`. Synthesized the three-file `configurable_cpu` production filelist with M2 and default IRQ, timer and address parameters. All four combinations of direct or BIU instruction fetch and combinational or synchronous macro ROM timing elaborated and passed Yosys netlist checks.

## Area and longest mapped path

| Fetch route | ROM interface | Generic cells | Combinational | Flip-flops | Longest mapped path |
|---|---|---:|---:|---:|---:|
| Direct | Combinational | 4,895 | 3,889 | 1,006 | 29 levels |
| BIU | Combinational | 4,895 | 3,889 | 1,006 | 29 levels |
| Direct | Synchronous macro | 4,899 | 3,892 | 1,007 | 28 levels |
| BIU | Synchronous macro | 4,899 | 3,892 | 1,007 | 28 levels |

Yosys `0.72+34` (`f91aacab1`) used the slang front end, `synth -flatten -noabc`, and `abc -g simple`. The cell count covers the CPU, register file, CSR, timer and bus interface. ROM storage and external peripherals are outside the synthesized boundary. Mapped standard-cell area in µm² and NAND2 gate equivalents require the target Liberty library. Yosys reports logical depth with `ltp -noff`. [Yosys documentation](https://yosyshq.readthedocs.io/projects/yosys/en/v0.55/cmd/ltp.html)

The deepest path in each mapped netlist starts at the Q pin of `gen_multi.reg_fsm_core_current_state[1]` and reaches the D pin of that same flip-flop on `i_clk_core`. It runs through the register-file read-address select, rs2 read mux, branch equality comparison, execute/commit logic and the next-state logic. The netlist connection check verified both endpoints. The HDS generic M2 depth target is 20 levels. ASIC path delay, setup/hold slack and achievable clock frequency require static timing analysis with characterized cells, the ROM and the interconnect.

The earlier published generic reference was 4,855 cells and 29 levels for combinational ROM, and 4,858 cells and 29 levels for macro ROM. Rebuilding the BIU variants from the older RTL at `ed3b48c` with this toolchain reproduced the current 4,895/29 and 4,899/28 results. [Overall specification](MRV-CPU-OVERALL-SPEC.md#measured-generic-size-and-depth)

## 800 MHz ASIC sign-off

The [input checklist](ASIC-800MHZ-SIGNOFF-INPUTS.md) lists the production wrapper, libraries, ROM timing, constraints and post-route inputs for the 1.25 ns target.

## Evidence

- [Machine-readable measurements and path traces](evidence/m2-synthesis-0c87529/metrics.json)
- [Yosys logs for all four M2 profiles and the earlier RTL comparison](evidence/m2-synthesis-0c87529/yosys-logs.zip)
