/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 | DEC-001, DEC-003, DEC-012, DEC-013.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_imem #(
    // Parameter Description: ROM read timing.
    // Parameter values: 0 combinational or 1 synchronous.
    // Parameter unit: none.
    parameter bit PARA_ROM_SYNC = 1'b0,
    // Parameter Description: Start of ROM window.
    // Parameter values: Word-aligned.
    // Parameter unit: byte address.
    parameter logic [31:0] PARA_ROM_BASE = 32'b0,
    // Parameter Description: Size of ROM window.
    // Parameter values: Positive multiple of four.
    // Parameter unit: bytes.
    parameter logic [31:0] PARA_ROM_BYTES = 32'h0000_2000
) (
    input  wire   i_clk,
    input  wire   i_rst_n,
    input  wire   i_req,
    input  wire   i_flush,
    input  wire   [31:0] i_addr,
    input  wire   [31:0] i_rom_data,
    output logic  o_rom_req,
    output logic  [31:0] o_rom_addr,
    output logic  [31:0] o_inst,
    output logic  o_inst_valid,
    output logic  o_inst_error
);
  logic [32:0] w_offset;
  logic w_mapped, w_request;
  assign w_offset = {1'b0, i_addr} - {1'b0, PARA_ROM_BASE};
  assign w_mapped = (w_offset < {1'b0, PARA_ROM_BYTES}) && (i_addr[1:0] == 2'b00);
  assign w_request = i_rst_n && i_req && !i_flush;
  // Top-level ROM address is a byte address. The storage wrapper forms its index.
  assign o_rom_addr = i_addr;
  assign o_inst = i_rom_data;

  if (PARA_ROM_SYNC) begin : g_sync
    logic reg_pending;
    // A launched request has exactly one response slot at the next edge.
    // i_req holds the Core at FETCH. Cancellation drains the slot at that edge.
    assign o_rom_req = w_request && !reg_pending && w_mapped;
    assign o_inst_error = w_request && !reg_pending && !w_mapped;
    assign o_inst_valid = w_request && (reg_pending || !w_mapped);

    always_ff @(posedge i_clk) begin
      if (!i_rst_n) reg_pending <= 1'b0;
      else reg_pending <= o_rom_req;
    end
  end else begin : g_comb
    assign o_rom_req = w_request && w_mapped;
    assign o_inst_error = w_request && !w_mapped;
    assign o_inst_valid = w_request;
  end
endmodule
