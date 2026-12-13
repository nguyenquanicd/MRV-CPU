`timescale 1ns / 1ps

//--------------------------------------
//Project: Mini RISC-V CPU
//Module:  Top-level CPU Core
//Function: Top-level Mini RV32I 5-stage multi-cycle core with APB3 BIU
//Author:  Thang Luong (superzeldalink)
//Page:    VLSI Technology
//--------------------------------------
module m_vlsit_mrv_cpu #(
    parameter [31:0] PARA_RESET_VECTOR = 32'h00001000,
    parameter [11:0] PARA_INT_VECTOR   = 12'h100
) (
    // Clock, Reset
    input logic i_clk,
    input logic i_rst_n,

    // Interrupt
    input logic i_interrupt,

    // IMEM interface
    output logic [31:0] o_imem_addr,
    input  logic [31:0] i_imem_data,

    // APB interface
    output logic [31:0] o_paddr,
    output logic [31:0] o_pwdata,
    input  logic [31:0] i_prdata,
    output logic        o_pwrite,
    output logic        o_psel,
    output logic        o_penable,
    input  logic        i_pready
);

  localparam logic [31:0] PARA_NOP_INSTR = 32'h00000013;

  logic [31:0] reg_pc;

  logic [31:0] reg_if_inst;
  logic        reg_if_take_interrupt;

  logic [31:0] reg_id_pc;
  logic [31:0] reg_id_data_r1;
  logic [31:0] reg_id_data_r2;
  logic [31:0] reg_id_imm;
  logic [ 3:0] reg_id_alu_sel;
  logic        reg_id_a_sel;
  logic        reg_id_b_sel;

  logic [31:0] reg_ex_alu_out;
  logic [31:0] reg_ex_store_data;

  logic        reg_interrupt_meta;
  logic        reg_interrupt_sync;
  logic        reg_interrupt_sync_d;
  logic        reg_irq_pending;

  logic [31:0] w_rf_data_r1;
  logic [31:0] w_rf_data_r2;
  logic [31:0] w_imm;
  logic [31:0] w_id_inst;
  logic [31:0] w_ex_alu_in_a;
  logic [31:0] w_ex_alu_in_b;
  logic [31:0] w_ex_alu_out;
  logic [31:0] w_wb_data;
  logic [31:0] w_biu_data_r;
  logic [ 4:0] w_ctrl_imm_sel;
  logic [ 3:0] w_ctrl_alu_sel;
  logic        w_ctrl_pc_sel;
  /* verilator lint_off UNUSEDSIGNAL */
  logic        w_ctrl_pc_sel_unused;
  /* verilator lint_on UNUSEDSIGNAL */
  logic [ 1:0] w_ctrl_wb_sel;
  logic        w_ctrl_reg_wen;
  logic        w_ctrl_a_sel;
  logic        w_ctrl_b_sel;
  logic        w_ctrl_mem_w;
  logic        w_ctrl_mem_r;
  logic        w_br_eq;
  logic        w_interrupt_edge;
  logic        w_interrupt_taken;
  logic        w_biu_stall;
  logic        w_biu_mem_r;
  logic        w_biu_mem_w;
  logic        w_rf_wen;
  logic [ 4:0] w_rf_rs_w;

  assign w_interrupt_edge = reg_interrupt_sync & ~reg_interrupt_sync_d;
  assign w_id_inst = reg_if_take_interrupt ? PARA_NOP_INSTR : reg_if_inst;

  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (~i_rst_n) begin
      reg_interrupt_meta   <= 1'b0;
      reg_interrupt_sync   <= 1'b0;
      reg_interrupt_sync_d <= 1'b0;
    end else begin
      reg_interrupt_meta   <= i_interrupt;
      reg_interrupt_sync   <= reg_interrupt_meta;
      reg_interrupt_sync_d <= reg_interrupt_sync;
    end
  end

  always_ff @(posedge i_clk or negedge i_rst_n) begin
    if (~i_rst_n) begin
      reg_irq_pending <= 1'b0;
    end else begin
      if (w_interrupt_edge) reg_irq_pending <= 1'b1;
      else if (w_interrupt_taken) reg_irq_pending <= 1'b0;
    end
  end

  assign o_imem_addr = reg_pc;

  m_vlsit_mrv_cpu_regfile u_regfile_0 (
      .i_clk    (i_clk),
      .i_rst_n  (i_rst_n),
      .i_rs_w   (w_rf_rs_w),
      .i_rs_r1  (w_id_inst[19:15]),
      .i_rs_r2  (w_id_inst[24:20]),
      .i_data_w (w_wb_data),
      .i_reg_wen(w_rf_wen),
      .o_data_r1(w_rf_data_r1),
      .o_data_r2(w_rf_data_r2)
  );

  m_vlsit_mrv_cpu_brcomp u_brcomp_0 (
      .i_data_a  (w_rf_data_r1),
      .i_data_b  (w_rf_data_r2),
      .o_br_equal(w_br_eq)
  );

  m_vlsit_mrv_cpu_ctrl u_ctrl_0 (
      .i_inst     (w_id_inst),
      .i_br_eq    (w_br_eq),
      .i_biu_stall(w_biu_stall),
      .i_interrupt(reg_if_take_interrupt),
      .o_imm_sel  (w_ctrl_imm_sel),
      .o_alu_sel  (w_ctrl_alu_sel),
      .o_pc_sel   ({w_ctrl_pc_sel_unused, w_ctrl_pc_sel}),
      .o_reg_wen  (w_ctrl_reg_wen),
      .o_a_sel    (w_ctrl_a_sel),
      .o_b_sel    (w_ctrl_b_sel),
      .o_mem_w    (w_ctrl_mem_w),
      .o_mem_r    (w_ctrl_mem_r),
      .o_wb_sel   (w_ctrl_wb_sel)
  );

  m_vlsit_mrv_cpu_immgen u_immgen_0 (
      .i_instr(w_id_inst[31:7]),
      .i_sel  (w_ctrl_imm_sel),
      .o_imm  (w_imm)
  );

  assign w_ex_alu_in_a = reg_id_a_sel ? reg_id_pc : reg_id_data_r1;
  assign w_ex_alu_in_b = reg_id_b_sel ? reg_id_imm : reg_id_data_r2;

  m_vlsit_mrv_cpu_alu u_alu_0 (
      .i_data_a(w_ex_alu_in_a),
      .i_data_b(w_ex_alu_in_b),
      .i_sel   (reg_id_alu_sel),
      .o_data  (w_ex_alu_out)
  );

  m_vlsit_mrv_cpu_biu u_biu_0 (
      .i_clk    (i_clk),
      .i_rst_n  (i_rst_n),
      .i_addr   (reg_ex_alu_out),
      .i_data_w (reg_ex_store_data),
      .o_data_r (w_biu_data_r),
      .i_mem_r  (w_biu_mem_r),
      .i_mem_w  (w_biu_mem_w),
      .o_paddr  (o_paddr),
      .o_pwdata (o_pwdata),
      .i_prdata (i_prdata),
      .o_pwrite (o_pwrite),
      .o_psel   (o_psel),
      .o_penable(o_penable),
      .i_pready (i_pready),
      .o_stall  (w_biu_stall)
  );

  m_vlsit_mrv_cpu_multicycle_reg #(
      .PARA_RESET_VECTOR(PARA_RESET_VECTOR),
      .PARA_INT_VECTOR  (PARA_INT_VECTOR),
      .PARA_NOP_INSTR   (PARA_NOP_INSTR)
  ) u_multicycle_reg_0 (
      .i_clk               (i_clk),
      .i_rst_n             (i_rst_n),
      .i_irq_pending       (reg_irq_pending),
      .i_imem_data         (i_imem_data),
      .i_biu_stall         (w_biu_stall),
      .i_rf_data_r1        (w_rf_data_r1),
      .i_rf_data_r2        (w_rf_data_r2),
      .i_imm               (w_imm),
      .i_id_rd             (w_id_inst[11:7]),
      .i_ctrl_alu_sel      (w_ctrl_alu_sel),
      .i_ctrl_pc_sel       (w_ctrl_pc_sel),
      .i_ctrl_jalr         (w_id_inst[6:0] == 7'b1100111),
      .i_ctrl_wb_sel       (w_ctrl_wb_sel),
      .i_ctrl_a_sel        (w_ctrl_a_sel),
      .i_ctrl_b_sel        (w_ctrl_b_sel),
      .i_ctrl_mem_r        (w_ctrl_mem_r),
      .i_ctrl_mem_w        (w_ctrl_mem_w),
      .i_ctrl_reg_wen      (w_ctrl_reg_wen),
      .i_ex_alu_out        (w_ex_alu_out),
      .i_biu_data_r        (w_biu_data_r),
      .o_interrupt_taken   (w_interrupt_taken),
      .o_biu_mem_r         (w_biu_mem_r),
      .o_biu_mem_w         (w_biu_mem_w),
      .o_wb_data           (w_wb_data),
      .o_rf_wen            (w_rf_wen),
      .o_rf_rs_w           (w_rf_rs_w),
      .o_pc                (reg_pc),
      .o_if_inst           (reg_if_inst),
      .o_if_take_interrupt (reg_if_take_interrupt),
      .o_id_pc             (reg_id_pc),
      .o_id_data_r1        (reg_id_data_r1),
      .o_id_data_r2        (reg_id_data_r2),
      .o_id_imm            (reg_id_imm),
      .o_id_alu_sel        (reg_id_alu_sel),
      .o_id_a_sel          (reg_id_a_sel),
      .o_id_b_sel          (reg_id_b_sel),
      .o_ex_alu_out        (reg_ex_alu_out),
      .o_ex_store_data     (reg_ex_store_data)
  );

endmodule
