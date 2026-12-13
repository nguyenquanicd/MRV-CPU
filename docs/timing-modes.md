# Single-cycle and multi-cycle timing comparison

This page records the shared configurable baseline at `19ceee0`. Run its original commands in a checkout of that revision. The current three-variant repo uses `python scripts/measure.py --out build/metrics` to reproduce the baseline and measure the independent variants using matching options.

The same `m_vlsit_mrv_cpu` elaborates as one CPU in either mode. `PARA_MULTI_CYCLE=0` uses the combinational execution path. `PARA_MULTI_CYCLE=1` registers the instruction and intermediate data between Fetch, Decode, Execute, and Complete.

| Registers | Mode | Logic levels | Generic cells | Longest path endpoints |
|---:|---|---:|---:|---|
| 32 | Single-cycle | 54 | 5,926 | Instruction input to the PC |
| 32 | Multi-cycle | 32 | 6,508 | PC through link-value/writeback logic to the register file |
| 16 | Single-cycle | 51 | 3,700 | Instruction input to the PC |
| 16 | Multi-cycle | 32 | 3,806 | PC through link-value/writeback logic to the register file |

Yosys 0.69+154 with slang, followed by `abc -g simple` and `ltp -noff`. All four runs enable the bit immediate instructions. The numbers count mapped combinational logic levels in the CPU netlist and exclude external ROM latency and physical wire delay. Multi-cycle reduces that depth by 41% with 32 registers and 37% with 16 registers. A non-memory instruction takes four cycles in multi-cycle mode and one cycle in single-cycle mode. Use cycles per instruction and the measured clock period together to compare execution time.

Reproduce the measurements from the repository root:

```sh
bash synth/run_generic.sh 0 1 0
bash synth/run_generic.sh 0 1 1
bash synth/run_generic.sh 1 1 0
bash synth/run_generic.sh 1 1 1
```

For a path delay in ns, run the Synopsys DC flow with the same library, clock and I/O assumptions for each mode:

```sh
MRV_TARGET_DB=/path/to/target.db MRV_CLK_FREQ_MHZ=50 CPU_MULTI_CYCLE=0 bash syn/dc/run_syn.sh
MRV_TARGET_DB=/path/to/target.db MRV_CLK_FREQ_MHZ=50 CPU_MULTI_CYCLE=1 bash syn/dc/run_syn.sh
```

The reports are `syn/dc/report/m0_c0_b1/timing.rpt` and `syn/dc/report/m1_c0_b1/timing.rpt`. Set the clock and I/O delays in the SDC to represent the actual ROM, APB bridge, and target integration. The DC flow requires a target library and a licensed installation. Neither is available in the environment used for the measurements above.
