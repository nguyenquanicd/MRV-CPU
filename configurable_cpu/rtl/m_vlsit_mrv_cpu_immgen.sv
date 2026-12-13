/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 Â§9 | RV32 immediate formats.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_immgen (
    input  wire   [31:0] i_inst,
    input  wire   [2:0]  i_format,
    output logic  [31:0] o_imm
);
  always_comb begin
    o_imm = {{20{i_inst[31]}}, i_inst[31:20]};
    case (i_format)
      3'd1: o_imm = {{20{i_inst[31]}}, i_inst[31:25], i_inst[11:7]};
      3'd2: o_imm = {{19{i_inst[31]}}, i_inst[31], i_inst[7],
                     i_inst[30:25], i_inst[11:8], 1'b0};
      3'd3: o_imm = {i_inst[31:12], 12'b0};
      3'd4: o_imm = {{11{i_inst[31]}}, i_inst[31], i_inst[19:12],
                     i_inst[20], i_inst[30:21], 1'b0};
      default: ;
    endcase
  end
endmodule
