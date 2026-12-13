/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 Â§9 | Arithmetic and indexed bits.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_alu (
    input  mrv_cpu_pkg::mrv_op_t i_op,
    input  wire   [31:0] i_a,
    input  wire   [31:0] i_imm,
    output logic  [31:0] o_value
);
  import mrv_cpu_pkg::*;
  logic [31:0] w_sum, w_mask, w_p, w_g;
  logic [7:0] w_group_p, w_group_g;
  logic [7:0] w_prefix_p [3:0];
  logic [7:0] w_prefix_g [3:0];
  assign w_p = i_a ^ i_imm;
  assign w_g = i_a & i_imm;
  assign w_prefix_p[0] = w_group_p;
  assign w_prefix_g[0] = w_group_g;

  // Four-bit carries stay local. A parallel prefix supplies each group's input.
  for (genvar group = 0; group < 8; group++) begin : g_group
    localparam int LPARA_BIT = 4 * group;
    logic [3:0] w_carry;
    assign w_group_p[group] = &w_p[LPARA_BIT+:4];
    assign w_group_g[group] =
        w_g[LPARA_BIT+3] |
        (w_p[LPARA_BIT+3] & w_g[LPARA_BIT+2]) |
        ((&w_p[LPARA_BIT+2+:2]) & w_g[LPARA_BIT+1]) |
        ((&w_p[LPARA_BIT+1+:3]) & w_g[LPARA_BIT]);
    if (group == 0) begin : g_first
      assign w_carry[0] = 1'b0;
    end else begin : g_upper
      assign w_carry[0] = w_prefix_g[3][group-1];
    end
    for (genvar idx = 1; idx < 4; idx++) begin : g_local
      assign w_carry[idx] = w_g[LPARA_BIT+idx-1] |
                            (w_p[LPARA_BIT+idx-1] & w_carry[idx-1]);
    end
    assign w_sum[LPARA_BIT+:4] = w_p[LPARA_BIT+:4] ^ w_carry;
  end

  for (genvar level = 0; level < 3; level++) begin : g_level
    localparam int LPARA_SPAN = 1 << level;
    for (genvar group = 0; group < 8; group++) begin : g_prefix
      if (group < LPARA_SPAN) begin : g_keep
        assign w_prefix_p[level+1][group] = w_prefix_p[level][group];
        assign w_prefix_g[level+1][group] = w_prefix_g[level][group];
      end else begin : g_extend
        assign w_prefix_p[level+1][group] = w_prefix_p[level][group] &
                                            w_prefix_p[level][group-LPARA_SPAN];
        assign w_prefix_g[level+1][group] = w_prefix_g[level][group] |
            (w_prefix_p[level][group] & w_prefix_g[level][group-LPARA_SPAN]);
      end
    end
  end
  assign w_mask = 32'b1 << i_imm[4:0];

  always_comb begin
    o_value = w_sum;
    case (i_op)
      ENUM_OP_LUI:   o_value = i_imm;
      ENUM_OP_BSETI: o_value = i_a | w_mask;
      ENUM_OP_BCLRI: o_value = i_a & ~w_mask;
      ENUM_OP_BEXTI: o_value = {31'b0, i_a[i_imm[4:0]]};
      default:       ;
    endcase
  end
endmodule
