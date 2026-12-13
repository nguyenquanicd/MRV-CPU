/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 Â§9 | Exact instruction and operand decode.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_ctrl (
    input  wire   [31:0] i_inst,
    output mrv_cpu_pkg::mrv_op_t o_op,
    output logic  [2:0] o_imm_format
);
  import mrv_cpu_pkg::*;
  logic w_rs1_used, w_rs2_used, w_rd_used;

  always_comb begin
    o_op = ENUM_OP_ILLEGAL;
    o_imm_format = 3'd0;
    w_rs1_used = 1'b0;
    w_rs2_used = 1'b0;
    w_rd_used = 1'b0;

    case (i_inst[6:0])
      7'b0110111: begin
        o_op = ENUM_OP_LUI;
        o_imm_format = 3'd3;
        w_rd_used = 1'b1;
      end
      7'b0010011: begin
        w_rs1_used = 1'b1;
        w_rd_used = 1'b1;
        case (i_inst[14:12])
          3'b000: o_op = ENUM_OP_ADDI;
          3'b001: begin
            case (i_inst[31:25])
              7'b0010100: o_op = ENUM_OP_BSETI;
              7'b0100100: o_op = ENUM_OP_BCLRI;
              default: ;
            endcase
          end
          3'b101: if (i_inst[31:25] == 7'b0100100) o_op = ENUM_OP_BEXTI;
          default: ;
        endcase
      end
      7'b0000011: begin
        if (i_inst[14:12] == 3'b010) o_op = ENUM_OP_LW;
        w_rs1_used = 1'b1;
        w_rd_used = 1'b1;
      end
      7'b0100011: begin
        if (i_inst[14:12] == 3'b010) o_op = ENUM_OP_SW;
        o_imm_format = 3'd1;
        w_rs1_used = 1'b1;
        w_rs2_used = 1'b1;
      end
      7'b1100011: begin
        case (i_inst[14:12])
          3'b000: o_op = ENUM_OP_BEQ;
          3'b001: o_op = ENUM_OP_BNE;
          default: ;
        endcase
        o_imm_format = 3'd2;
        w_rs1_used = 1'b1;
        w_rs2_used = 1'b1;
      end
      7'b1101111: begin
        o_op = ENUM_OP_JAL;
        o_imm_format = 3'd4;
        w_rd_used = 1'b1;
      end
      7'b1100111: begin
        if (i_inst[14:12] == 3'b000) o_op = ENUM_OP_JALR;
        w_rs1_used = 1'b1;
        w_rd_used = 1'b1;
      end
      7'b1110011: begin
        case (i_inst[14:12])
          3'b000: begin
            case (i_inst)
              32'h3020_0073: o_op = ENUM_OP_MRET;
              32'h1050_0073: o_op = ENUM_OP_WFI;
              default: ;
            endcase
          end
          3'b001: o_op = ENUM_OP_CSRRW;
          3'b010: o_op = ENUM_OP_CSRRS;
          3'b011: o_op = ENUM_OP_CSRRC;
          default: ;
        endcase
        w_rs1_used = (i_inst[14:12] != 3'b000);
        w_rd_used = w_rs1_used;
      end
      default: ;
    endcase

    if ((w_rs1_used && i_inst[19]) || (w_rs2_used && i_inst[24]) ||
        (w_rd_used && i_inst[11])) o_op = ENUM_OP_ILLEGAL;
  end
endmodule
