`timescale 1ns / 1ps

//--------------------------------------
//Project: Mini RISC-V CPU
//Module:  Control Logic
//Function: Decode and control signal generation
//Author:  Thang Luong (superzeldalink)
//Page:    VLSI Technology
//--------------------------------------
module m_vlsit_mrv_cpu_ctrl #(
    parameter bit PARA_BIT_IMM = 1'b1,
    parameter bit PARA_COMPACT_REGS = 1'b0
) (
    input  logic [31:0] i_inst,
    input  logic        i_br_eq,
    input  logic        i_biu_stall,
    output logic [ 4:0] o_imm_sel,
    output logic [ 3:0] o_alu_sel,
    output logic [ 1:0] o_pc_sel,
    output logic        o_jalr,
    output logic        o_reg_wen,
    output logic        o_b_sel,
    output logic        o_a_sel,
    output logic        o_mem_w,
    output logic        o_mem_r,
    output logic [ 1:0] o_wb_sel
);

  logic [ 6:0] w_opcode;
  logic [ 2:0] w_funct3;
  logic [ 6:0] w_funct7;
  logic        w_r_type;
  logic        w_i_type;
  logic        w_load;
  logic        w_store;
  logic        w_jalr;
  logic        w_reads_rs1;
  logic        w_reads_rs2;
  logic        w_writes_rd;
  logic        w_registers_valid;
  logic        w_branch;
  logic        w_branch_taken;
  logic        w_bit_imm;
  logic [ 3:0] w_bit_alu_sel;
  logic        w_jal;
  logic        w_lui;
  logic        w_auipc;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [11:0] w_unused_inst_bits;
  /* verilator lint_on UNUSEDSIGNAL */

  assign w_opcode = i_inst[6:0];
  assign w_funct3 = i_inst[14:12];
  assign w_funct7 = i_inst[31:25];
  assign w_unused_inst_bits = {i_inst[23:20], i_inst[18:15], i_inst[10:7]};

  assign w_r_type = (w_opcode == 7'b0110011) &&
                    (((w_funct7 == 7'b0000000) &&
                      ((w_funct3 == 3'b000) || (w_funct3 == 3'b110) || (w_funct3 == 3'b111))) ||
                     ((w_funct7 == 7'b0100000) && (w_funct3 == 3'b000)));
  assign w_i_type = (w_opcode == 7'b0010011) &&
                    ((w_funct3 == 3'b000) || (w_funct3 == 3'b110) || (w_funct3 == 3'b111));
  assign w_load  = (w_opcode == 7'b0000011) && (w_funct3 == 3'b010); // lw
  assign w_store = (w_opcode == 7'b0100011) && (w_funct3 == 3'b010); // sw
  assign w_branch = (w_opcode == 7'b1100011) &&
                    ((w_funct3 == 3'b000) || (w_funct3 == 3'b001));
  assign w_branch_taken = w_branch && (i_br_eq ^ w_funct3[0]);

  always_comb begin
    w_bit_alu_sel = 4'b0000;
    if (PARA_BIT_IMM && (w_opcode == 7'b0010011)) begin
      case ({w_funct7, w_funct3})
        10'b0010100_001: w_bit_alu_sel = 4'b0010; // bseti
        10'b0100100_001: w_bit_alu_sel = 4'b0011; // bclri
        10'b0110100_001: w_bit_alu_sel = 4'b0100; // binvi
        10'b0100100_101: w_bit_alu_sel = 4'b0101; // bexti
        default: w_bit_alu_sel = 4'b0000;
      endcase
    end
  end

  assign w_bit_imm = |w_bit_alu_sel;
  assign w_jalr  = (w_opcode == 7'b1100111) && (w_funct3 == 3'b000);
  assign w_jal   = (w_opcode == 7'b1101111);
  assign w_lui   = (w_opcode == 7'b0110111);
  assign w_auipc = (w_opcode == 7'b0010111);

  assign w_reads_rs1 = w_r_type | w_i_type | w_bit_imm | w_load | w_store | w_branch | w_jalr;
  assign w_reads_rs2 = w_r_type | w_store | w_branch;
  assign w_writes_rd = w_r_type | w_i_type | w_bit_imm | w_load | w_jal | w_jalr | w_lui | w_auipc;
  assign w_registers_valid = !PARA_COMPACT_REGS ||
                             !((w_reads_rs1 && i_inst[19]) ||
                               (w_reads_rs2 && i_inst[24]) ||
                               (w_writes_rd && i_inst[11]));

  assign o_mem_r = w_registers_valid & w_load;
  assign o_mem_w = w_registers_valid & w_store;
  assign o_jalr = w_jalr;
  assign o_pc_sel = i_biu_stall ? 2'b10 :
                    {1'b0, w_registers_valid & (w_jal | w_jalr | w_branch_taken)};
  // Operand selection runs in parallel with the checks that gate side effects.
  assign o_imm_sel = {w_jal, w_lui | w_auipc, w_branch, w_store,
                      w_i_type | w_bit_imm | w_load | w_jalr};
  assign o_a_sel = w_branch | w_jal | w_auipc;
  assign o_b_sel = ~w_r_type;
  assign o_reg_wen = ~i_biu_stall & w_registers_valid & w_writes_rd;
  assign o_wb_sel = w_load ? 2'b00 : (w_jal | w_jalr) ? 2'b10 : 2'b01;

  assign o_alu_sel = w_bit_imm ? w_bit_alu_sel :
                     w_r_type ? {w_funct7[5], w_funct3} :
                     w_i_type ? {1'b0, w_funct3} :
                     w_lui ? 4'b1001 : 4'b0000;

endmodule
