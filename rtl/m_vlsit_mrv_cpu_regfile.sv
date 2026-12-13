`timescale 1ns / 1ps

//--------------------------------------
//Project: Mini RISC-V CPU
//Module:  Register File
//Function: 32 x 32 register file with per-register reset validity
//Author:  Thang Luong (superzeldalink)
//Page:    VLSI Technology
//--------------------------------------
module m_vlsit_mrv_cpu_regfile #(
    parameter bit PARA_COMPACT_REGS = 1'b0
) (
    input  logic        i_clk,
    input  logic        i_rst_n,
    input  logic [ 4:0] i_rs_w,
    input  logic [ 4:0] i_rs_r1,
    input  logic [ 4:0] i_rs_r2,
    input  logic [31:0] i_data_w,
    input  logic        i_reg_wen,
    output logic [31:0] o_data_r1,
    output logic [31:0] o_data_r2
);

  localparam int REG_COUNT = PARA_COMPACT_REGS ? 16 : 32;
  localparam int REG_INDEX_WIDTH = $clog2(REG_COUNT);
  logic [31:0] reg_data [1:REG_COUNT-1];
  logic [REG_COUNT-1:1] reg_valid;

  // Only the validity bits need reset. Unwritten registers still read zero.
  for (genvar index = 1; index < REG_COUNT; index++) begin : g_register
    logic w_write;
    assign w_write = i_reg_wen && (i_rs_w == 5'(index));

    always_ff @(posedge i_clk) begin
      if (i_rst_n && w_write) reg_data[index] <= i_data_w;
      if (!i_rst_n) reg_valid[index] <= 1'b0;
      else if (w_write) reg_valid[index] <= 1'b1;
    end
  end

  function automatic logic [31:0] read_register(input logic [4:0] index);
    logic [REG_INDEX_WIDTH-1:0] address;
    address = index[REG_INDEX_WIDTH-1:0];
    if (index == 5'd0 || (PARA_COMPACT_REGS && index[4])) return 32'b0;
    if (!reg_valid[address]) return 32'b0;
    return reg_data[address];
  endfunction

  assign o_data_r1 = read_register(i_rs_r1);
  assign o_data_r2 = read_register(i_rs_r2);

endmodule
