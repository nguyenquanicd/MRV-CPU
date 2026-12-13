# Simulation Quick Start

## Available tests
- `instructions_test`
- `fibonacci`
- `sort_dmem`

## 1) Run with Verilator
```bash
export MRV_CPU_HOME=$(pwd)
cd sim/verilator

# Optional: rebuild imem.hex from source (test.S/test.c)
make hex TEST=instructions_test

# Build and run selected test
make run TEST=instructions_test
```

## 2) Run with VCS
```bash
export MRV_CPU_HOME=$(pwd)
cd sim/vcs

# Optional: rebuild imem.hex from source (test.S/test.c)
make hex TEST=instructions_test

# Build and run selected test
make run TEST=instructions_test
```

## Notes
- `make run TEST=...` now syncs both files before build/run:
  - `sim/tests/<TEST>/imem.hex`
  - `sim/tests/<TEST>/tb.sv`
- If your tool is not in `PATH`, set it explicitly, e.g.:
  - `make VERILATOR=/path/to/verilator run TEST=fibonacci`
