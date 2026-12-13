/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 | Instruction and stage payload types.
 */
`timescale 1ns/1ps

package mrv_cpu_pkg;
  typedef enum logic [4:0] {
    ENUM_OP_ILLEGAL, ENUM_OP_LUI, ENUM_OP_ADDI, ENUM_OP_LW, ENUM_OP_SW,
    ENUM_OP_BEQ, ENUM_OP_BNE, ENUM_OP_JAL, ENUM_OP_JALR, ENUM_OP_BSETI,
    ENUM_OP_BCLRI, ENUM_OP_BEXTI, ENUM_OP_CSRRW, ENUM_OP_CSRRS,
    ENUM_OP_CSRRC, ENUM_OP_MRET, ENUM_OP_WFI
  } mrv_op_t;

  typedef struct packed {
    mrv_op_t op;
    logic [31:0] a;
    logic [31:0] b;
    logic [31:0] imm;
    logic [3:0] rd;
    logic [11:0] csr;
    logic csr_write;
    logic [31:0] instruction;
  } mrv_decode_t;

  typedef struct packed {
    mrv_op_t op;
    logic [31:0] value;
    logic [31:0] store_data;
    logic [31:0] next_pc;
    logic [3:0] rd;
    logic write_rd;
    logic [11:0] csr;
    logic csr_write;
    logic [31:0] csr_value;
    logic trap;
    logic [3:0] cause;
    logic [31:0] trap_value;
  } mrv_execute_t;
endpackage
