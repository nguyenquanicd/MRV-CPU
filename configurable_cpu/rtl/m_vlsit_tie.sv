/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : Technology-neutral version-field tie. Map constants to tie cells in the ASIC flow.
 */
`timescale 1ns/1ps

module m_vlsit_tie #(
    // Parameter Description: Tie output width.
    // Parameter values: Positive.
    // Parameter unit: bits.
    parameter logic [31:0] PARA_W = 32'd1,
    // Parameter Description: Tie output value.
    // Parameter values: Any representable bit vector.
    // Parameter unit: none.
    parameter logic [31:0] PARA_VALUE = '0
) (
  // Constant output
  output logic [PARA_W-1:0] o_tie
);
  assign o_tie = PARA_VALUE[0+:PARA_W];
endmodule
