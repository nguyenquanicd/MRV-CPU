# Makefile for RISC-V RV32I CPU Testbench
# Uses VCS for simulation and FSDB for waveform dumping

# Directories
RTL_DIR    := $(MRV_CPU_HOME)/rtl
SIM_ROOT   := $(MRV_CPU_HOME)/sim
TESTS_DIR  := $(SIM_ROOT)/tests
TEST       ?= instructions_test
TEST_DIR   := $(TESTS_DIR)/$(TEST)
SW_DIR     := $(TEST_DIR)/sw
SIM_DIR    := $(shell pwd)
TB_SRC     ?= $(TEST_DIR)/tb.sv
TB_LOCAL   := $(SIM_DIR)/tb.sv
SW_SRC     ?= $(firstword $(wildcard $(TEST_DIR)/test.S $(SW_DIR)/test.S $(TEST_DIR)/test.c $(SW_DIR)/test.c))
SW_LINKER  ?= $(MRV_CPU_HOME)/utils/linker.ld
IMEM_HEX   ?= $(TEST_DIR)/imem.hex
IMEM_BASE  ?= auto

# Compiler
VCS ?= vcs
CPU_MULTI_CYCLE ?= 0

# Source file lists
RTL_FILELIST  = $(RTL_DIR)/filelist.f
TB_LIB_SRCS   = $(SIM_ROOT)/lib/apb_slave_bfm.sv \
                $(SIM_ROOT)/lib/imem.sv
TB_BUILD_SRCS = $(TB_LIB_SRCS) $(TB_LOCAL)

# VCS flags
VCS_FLAGS = -full64 \
            -sverilog \
            +v2k \
            -debug_access+all \
            -timescale=1ns/1ps \
            -kdb

# Build targets
.PHONY: all clean run simc hex sync_hex sync_tb

all: simv

simv: sync_tb $(RTL_FILELIST) $(TB_LIB_SRCS)
	@mkdir -p $(SIM_DIR)
	MRV_CPU_HOME=$(MRV_CPU_HOME) $(VCS) $(VCS_FLAGS) -pvalue+tb.MULTI_CYCLE=$(CPU_MULTI_CYCLE) -f $(RTL_FILELIST) $(TB_BUILD_SRCS) -o $(SIM_DIR)/simv

sync_hex:
	cp $(IMEM_HEX) $(SIM_DIR)/imem.hex

sync_tb:
	@mkdir -p $(SIM_DIR)
	@if [ ! -f "$(TB_LOCAL)" ] || ! cmp -s "$(TB_SRC)" "$(TB_LOCAL)"; then \
		cp "$(TB_SRC)" "$(TB_LOCAL)"; \
	fi

# Run simulation
ifneq ($(TEST),control_bits)
run verdi: sync_hex
endif
run: simv
	cd $(SIM_DIR) && ./simv +fsdb+file=$(SIM_DIR)/wave.fsdb

# Run with GUI (Verdi)
verdi: simv
	cd $(SIM_DIR) && ./simv +fsdb+file=$(SIM_DIR)/wave.fsdb
	verdi -ssf $(SIM_DIR)/wave.fsdb &

# Build imem.hex from source (requires riscv64-unknown-elf-gcc)
# Default test is "instructions_test". Override with e.g.:
# make TEST=my_test hex
# or
# make hex SW_SRC=$(TEST_DIR)/foo.S
hex: $(SW_SRC)
	python3 $(MRV_CPU_HOME)/utils/build_imem.py $(SW_SRC) --linker $(SW_LINKER) --out-hex $(IMEM_HEX) --work-dir $(TEST_DIR) --base-addr $(IMEM_BASE)
	cp $(IMEM_HEX) $(SIM_DIR)/imem.hex

# Clean build artifacts
clean:
	rm -rf csrc simv DVEfiles AN.DB *.fsdb *.vcd *.log tb.sv
	rm -f $(TEST_DIR)/*.elf $(TEST_DIR)/*.bin $(TEST_DIR)/*.dump
