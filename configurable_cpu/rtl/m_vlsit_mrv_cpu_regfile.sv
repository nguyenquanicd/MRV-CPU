/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 M05 | 15 writable registers.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_regfile (
    input  wire   i_clk,
    input  wire   i_rst_n,
    input  wire   [3:0] i_rs1,
    input  wire   [3:0] i_rs2,
    input  wire   [3:0] i_rd,
    input  wire   i_write,
    input  wire   [31:0] i_data,
    output logic  [31:0] o_a,
    output logic  [31:0] o_b
);
  logic [31:0] reg_words [15:1];
  logic [15:0] reg_valid;

  assign o_a = (i_rs1 != 0 && reg_valid[i_rs1]) ? reg_words[i_rs1] : 32'b0;
  assign o_b = (i_rs2 != 0 && reg_valid[i_rs2]) ? reg_words[i_rs2] : 32'b0;

  always_ff @(posedge i_clk) begin
    if (!i_rst_n) reg_valid <= '0;
    else if (i_write && (i_rd != 4'b0)) reg_valid[i_rd] <= 1'b1;
  end

  always_ff @(posedge i_clk) begin
    if (i_rst_n && i_write && (i_rd != 4'b0)) reg_words[i_rd] <= i_data;
  end
endmodule
