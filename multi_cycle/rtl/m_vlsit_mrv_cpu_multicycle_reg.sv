`timescale 1ns / 1ps

//--------------------------------------
//Project: Mini RISC-V CPU
//Module:  Multi-cycle Register Block
//Function: Sequential state and pipeline registers for the CPU core
//Author:  Thang Luong (superzeldalink)
//Page:    VLSI Technology
//--------------------------------------
module m_vlsit_mrv_cpu_multicycle_reg #(
    parameter [31:0] PARA_RESET_VECTOR = 32'h00001000,
    parameter [11:0] PARA_INT_VECTOR   = 12'h100,
    parameter [31:0] PARA_NOP_INSTR    = 32'h00000013
) (
    input  logic        i_clk,
    input  logic        i_rst_n,
    input  logic        i_irq_pending,
    input  logic [31:0] i_imem_data,
    input  logic        i_biu_stall,
    input  logic [31:0] i_rf_data_r1,
    input  logic [31:0] i_rf_data_r2,
    input  logic [31:0] i_imm,
    input  logic [ 4:0] i_id_rd,
    input  logic [ 3:0] i_ctrl_alu_sel,
    input  logic        i_ctrl_pc_sel,
    input  logic        i_ctrl_jalr,
    input  logic [ 1:0] i_ctrl_wb_sel,
    input  logic        i_ctrl_a_sel,
    input  logic        i_ctrl_b_sel,
    input  logic        i_ctrl_mem_r,
    input  logic        i_ctrl_mem_w,
    input  logic        i_ctrl_reg_wen,
    input  logic [31:0] i_ex_alu_out,
    input  logic [31:0] i_biu_data_r,
    output logic        o_interrupt_taken,
    output logic        o_biu_mem_r,
    output logic        o_biu_mem_w,
    output logic [31:0] o_wb_data,
    output logic        o_rf_wen,
    output logic [ 4:0] o_rf_rs_w,
    output logic [31:0] o_pc,
    output logic [31:0] o_if_inst,
    output logic        o_if_take_interrupt,
    output logic [31:0] o_id_pc,
    output logic [31:0] o_id_data_r1,
    output logic [31:0] o_id_data_r2,
    output logic [31:0] o_id_imm,
    output logic [ 3:0] o_id_alu_sel,
    output logic        o_id_a_sel,
    output logic        o_id_b_sel,
    output logic [31:0] o_ex_alu_out,
    output logic [31:0] o_ex_store_data
);

  localparam logic [2:0] ST_IF = 3'b000;
  localparam logic [2:0] ST_ID = 3'b001;
  localparam logic [2:0] ST_EX = 3'b010;
  localparam logic [2:0] ST_MEM = 3'b011;
  logic [2:0] reg_state;
  logic [2:0] w_state_next;
  logic [31:0] reg_if_pc;
  logic [4:0]  reg_id_rd;
  logic        reg_id_pc_sel;
  logic        reg_id_jalr;
  logic [1:0]  reg_id_wb_sel;
  logic        reg_id_mem_r;
  logic        reg_id_mem_w;
  logic        reg_id_reg_wen;
  logic [31:0] reg_ex_pc_next;
  logic [31:0] reg_ex_pc_save;
  logic [4:0]  reg_ex_rd;
  logic [1:0]  reg_ex_wb_sel;
  logic        reg_ex_mem_r;
  logic        reg_ex_mem_w;
  logic        reg_ex_reg_wen;

  assign o_interrupt_taken = (reg_state == ST_IF) && i_irq_pending;
  assign o_biu_mem_r = (reg_state == ST_MEM) && reg_ex_mem_r;
  assign o_biu_mem_w = (reg_state == ST_MEM) && reg_ex_mem_w;
  assign o_wb_data = (reg_ex_wb_sel == 2'b11) ? reg_ex_pc_save :
                     (reg_ex_wb_sel == 2'b00) ? i_biu_data_r :
                     (reg_ex_wb_sel == 2'b10) ? (reg_ex_pc_save + 32'd4) :
                     o_ex_alu_out;
  assign o_rf_wen = (reg_state == ST_MEM) && (~i_biu_stall) && ((reg_ex_wb_sel == 2'b11) || reg_ex_reg_wen);
  assign o_rf_rs_w = (reg_ex_wb_sel == 2'b11) ? 5'd1 : reg_ex_rd;

  always_comb begin
    w_state_next = reg_state;

    unique casez (reg_state)
      ST_IF:   w_state_next = ST_ID;
      ST_ID:   w_state_next = ST_EX;
      ST_EX:   w_state_next = ST_MEM;
      ST_MEM:  w_state_next = i_biu_stall ? ST_MEM : ST_IF;
      default: w_state_next = ST_IF;
    endcase
  end

  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (~i_rst_n) begin
      reg_state           <= ST_IF;
      o_pc                <= PARA_RESET_VECTOR;
      o_if_inst           <= PARA_NOP_INSTR;
      reg_if_pc           <= PARA_RESET_VECTOR;
      o_if_take_interrupt <= 1'b0;
      o_id_pc             <= 32'b0;
      o_id_data_r1        <= 32'b0;
      o_id_data_r2        <= 32'b0;
      o_id_imm            <= 32'b0;
      reg_id_rd           <= 5'b0;
      o_id_alu_sel        <= 4'b0;
      reg_id_pc_sel       <= 1'b0;
      reg_id_jalr         <= 1'b0;
      reg_id_wb_sel       <= 2'b0;
      o_id_a_sel          <= 1'b0;
      o_id_b_sel          <= 1'b0;
      reg_id_mem_r        <= 1'b0;
      reg_id_mem_w        <= 1'b0;
      reg_id_reg_wen      <= 1'b0;
      o_ex_alu_out        <= 32'b0;
      o_ex_store_data     <= 32'b0;
      reg_ex_pc_next      <= PARA_RESET_VECTOR;
      reg_ex_pc_save      <= 32'b0;
      reg_ex_rd           <= 5'b0;
      reg_ex_wb_sel       <= 2'b0;
      reg_ex_mem_r        <= 1'b0;
      reg_ex_mem_w        <= 1'b0;
      reg_ex_reg_wen      <= 1'b0;
    end else begin
      reg_state <= w_state_next;

      unique casez (reg_state)
        ST_IF: begin
          o_if_inst           <= i_imem_data;
          reg_if_pc           <= o_pc;
          o_if_take_interrupt <= o_interrupt_taken;
        end

        ST_ID: begin
          o_id_pc             <= reg_if_pc;
          o_id_data_r1        <= i_rf_data_r1;
          o_id_data_r2        <= i_rf_data_r2;
          o_id_imm            <= i_imm;
          reg_id_rd           <= i_id_rd;
          o_id_alu_sel        <= i_ctrl_alu_sel;
          reg_id_pc_sel       <= i_ctrl_pc_sel;
          reg_id_jalr         <= i_ctrl_jalr;
          reg_id_wb_sel       <= i_ctrl_wb_sel;
          o_id_a_sel          <= i_ctrl_a_sel;
          o_id_b_sel          <= i_ctrl_b_sel;
          reg_id_mem_r        <= i_ctrl_mem_r;
          reg_id_mem_w        <= i_ctrl_mem_w;
          reg_id_reg_wen      <= i_ctrl_reg_wen;
        end

        ST_EX: begin
          o_ex_alu_out <= i_ex_alu_out;
          o_ex_store_data <= o_id_data_r2;
          reg_ex_pc_next         <= (reg_id_wb_sel == 2'b11) ? {20'b0, PARA_INT_VECTOR} :
                                    (reg_id_pc_sel ? (reg_id_jalr ? {i_ex_alu_out[31:2], 2'b00} :
                                                     i_ex_alu_out) : (o_id_pc + 32'd4));
          reg_ex_pc_save         <= o_id_pc;
          reg_ex_rd              <= reg_id_rd;
          reg_ex_wb_sel          <= reg_id_wb_sel;
          reg_ex_mem_r           <= reg_id_mem_r;
          reg_ex_mem_w           <= reg_id_mem_w;
          reg_ex_reg_wen         <= reg_id_reg_wen;
        end

        ST_MEM: begin
          if (~i_biu_stall) begin
            o_pc <= reg_ex_pc_next;
          end
        end

        default: begin
        end
      endcase
    end
  end

endmodule
