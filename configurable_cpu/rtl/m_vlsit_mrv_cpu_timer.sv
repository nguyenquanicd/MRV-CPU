/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 Â§11.5 | DEC-011.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_timer #(
    // Parameter Description: Timer countdown width.
    // Parameter values: 1 through 32.
    // Parameter unit: bits.
    parameter int unsigned PARA_TIMER_W = 20,
    // Parameter Description: Timer prescale period.
    // Parameter values: Positive, with 1 bypassing division.
    // Parameter unit: clock cycles.
    parameter int unsigned PARA_TIMER_DIV = 800
) (
    input  wire   i_clk,
    input  wire   i_rst_n,
    input  wire   i_command,
    input  wire   [PARA_TIMER_W-1:0] i_count,
    output logic  o_busy,
    output logic  o_expired
);
  logic [PARA_TIMER_W-1:0] reg_count;
  logic w_tick;
  assign o_busy = |reg_count;

  if (PARA_TIMER_DIV > 1) begin : g_prescale
    localparam int unsigned LPARA_DIV_W = $clog2(PARA_TIMER_DIV);
    localparam logic [LPARA_DIV_W-1:0] LPARA_LAST = LPARA_DIV_W'(PARA_TIMER_DIV - 1);
    logic [LPARA_DIV_W-1:0] reg_div;
    assign w_tick = (reg_div == LPARA_LAST);

    always_ff @(posedge i_clk) begin
      if (!i_rst_n || i_command || !o_busy || w_tick) reg_div <= '0;
      else reg_div <= reg_div + 1'b1;
    end
  end else begin : g_every_cycle
    assign w_tick = 1'b1;
  end

  always_ff @(posedge i_clk) begin
    if (!i_rst_n) begin
      reg_count <= '0;
      o_expired <= 1'b0;
    end else if (i_command) begin
      reg_count <= i_count;
      o_expired <= 1'b0;
    end else if (o_busy && w_tick) begin
      reg_count <= reg_count - 1'b1;
      if (reg_count == PARA_TIMER_W'(1)) o_expired <= 1'b1;
    end
  end
endmodule
