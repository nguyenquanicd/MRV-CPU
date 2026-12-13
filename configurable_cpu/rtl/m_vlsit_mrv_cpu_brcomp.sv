/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 Â§9 | Branch equality.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_brcomp (
    input  wire   [31:0] i_a,
    input  wire   [31:0] i_b,
    output logic  o_equal
);
  assign o_equal = (i_a == i_b);
endmodule
