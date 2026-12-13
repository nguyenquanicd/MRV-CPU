# Simulation Quick Start

## Available tests
- `instructions_test`: RV32I instruction sanity (ALU, load/store, branch/jump, interrupt return path).
- `fibonacci`: Generates first 10 Fibonacci numbers to DMEM; ISR overwrites `fib[0]` with `fib[2]+fib[4]`.
- `sort_dmem`: Writes unsorted values to DMEM, counts frequencies, and writes sorted output to DMEM.

## Run simulation

### Optional: rebuild imem.hex from source (test.S/test.c)
```bash
make hex TEST=instructions_test
```

### Build and run selected test
```bash
make run TEST=instructions_test
```

## Notes
- `make run TEST=...` now syncs both files before build/run:
  - `sim/tests/<TEST>/imem.hex`
  - `sim/tests/<TEST>/tb.sv`
- If your tool is not in `PATH`, set it explicitly, e.g.:
  - `make VERILATOR=/path/to/verilator run TEST=fibonacci`

Run the immediate bit operations, BNE, and register-reset regression with
`make -f "$MRV_CPU_HOME/sim/Makefile" run TEST=control_bits` from a simulation build directory. Pass `VL_EXTRA_FLAGS=-GCOMPACT_REGS=1` to test the
16-register configuration, or `VL_EXTRA_FLAGS=-GENABLE_BIT_IMM=0` to test with the bit
operations disabled.
For ROM builds, `SW_MARCH=rv32i_zbs` enables the optional bit mnemonics and
`SW_OPTIMIZE=s` requests size optimization for C.
Use `SW_MABI=ilp32e` with `SW_MARCH=rv32e` or `SW_MARCH=rv32e_zbs` for the 16-register configuration.


## Select CPU timing

```sh
make -f "$MRV_CPU_HOME/sim/Makefile" run TEST=instructions_test CPU_MULTI_CYCLE=0
make -f "$MRV_CPU_HOME/sim/Makefile" run TEST=instructions_test CPU_MULTI_CYCLE=1
```

Use separate build directories for concurrent runs. Both mode values use the same ROM image and assertions.
