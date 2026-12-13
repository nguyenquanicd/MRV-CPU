`timescale 1ns / 1ps

//--------------------------------------
//Project: Mini RISC-V CPU
//Module:  Arithmetic Logic Unit (ALU)
//Function: ALU datapath operations
//Author:  Thang Luong (superzeldalink)
//Page:    VLSI Technology
//--------------------------------------
module m_vlsit_mrv_cpu_alu #(
    parameter bit PARA_BIT_IMM = 1'b1
) (
    input  logic [31:0] i_data_a,
    input  logic [31:0] i_data_b,
    input  logic [ 3:0] i_sel,
    output logic [31:0] o_data
);

  logic [31:0] w_addsub_result;
  logic [31:0] w_addsub_b;
  logic [31:0] w_a_or_b;
  logic [31:0] w_a_and_b;
  logic [31:0] w_bit_mask;

  logic [7:0] w_group_generate [0:3];
  logic [7:0] w_group_propagate [0:3];
  logic [7:0] w_group_carry;

  // Four-bit sums share a parallel carry tree for both add and subtract.
  assign w_addsub_b = i_data_b ^ {32{i_sel[3]}};
  assign w_group_carry[0] = i_sel[3];

  for (genvar group = 0; group < 8; group++) begin : g_sum
    localparam int LSB = group * 4;
    logic [3:0] w_a, w_b;
    logic [4:0] w_sum_without_carry;

    assign w_a = i_data_a[LSB+:4];
    assign w_b = w_addsub_b[LSB+:4];
    assign w_sum_without_carry = {1'b0, w_a} + {1'b0, w_b};
    assign w_group_generate[0][group] = w_sum_without_carry[4];
    assign w_group_propagate[0][group] = &(w_a | w_b);
    assign w_addsub_result[LSB+:4] = w_sum_without_carry[3:0] + {3'b0, w_group_carry[group]};
  end

  for (genvar stage = 0; stage < 3; stage++) begin : g_prefix
    for (genvar group = 0; group < 8; group++) begin : g_group
      if (group >= (1 << stage)) begin : g_combine
        localparam int PREV = group - (1 << stage);
        assign w_group_generate[stage+1][group] = w_group_generate[stage][group] |
            (w_group_propagate[stage][group] & w_group_generate[stage][PREV]);
        assign w_group_propagate[stage+1][group] =
            w_group_propagate[stage][group] & w_group_propagate[stage][PREV];
      end else begin : g_forward
        assign w_group_generate[stage+1][group] = w_group_generate[stage][group];
        assign w_group_propagate[stage+1][group] = w_group_propagate[stage][group];
      end
    end
  end

  for (genvar group = 1; group < 8; group++) begin : g_carry
    assign w_group_carry[group] = w_group_generate[3][group-1] |
        (w_group_propagate[3][group-1] & i_sel[3]);
  end

  assign w_bit_mask      = PARA_BIT_IMM ? (32'b1 << i_data_b[4:0]) : 32'b0;

  assign w_a_or_b        = i_data_a | i_data_b;
  assign w_a_and_b       = i_data_a & i_data_b;

  always_comb begin
    casez (i_sel[2:0])
      3'b000:  o_data = w_addsub_result;
      3'b110:  o_data = w_a_or_b;
      3'b111:  o_data = w_a_and_b;
      3'b001:  o_data = i_data_b;
      3'b010:  o_data = PARA_BIT_IMM ? (i_data_a | w_bit_mask) : '0;
      3'b011:  o_data = PARA_BIT_IMM ? (i_data_a & ~w_bit_mask) : '0;
      3'b100:  o_data = PARA_BIT_IMM ? (i_data_a ^ w_bit_mask) : '0;
      3'b101:  o_data = PARA_BIT_IMM ? {31'b0, |(i_data_a & w_bit_mask)} : '0;
      default: o_data = '0;
    endcase
  end
endmodule
