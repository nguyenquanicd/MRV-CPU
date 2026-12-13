`timescale 1ns / 1ps

//--------------------------------------
//Project: Mini RISC-V CPU
//Module:  Top-level CPU Core
//Function: Top-level Mini RV32I core with selectable instruction timing with APB3 BIU
//Author:  Thang Luong (superzeldalink)
//Page:    VLSI Technology
//--------------------------------------
module m_vlsit_mrv_cpu #(
    parameter [31:0] PARA_RESET_VECTOR = 32'h00001000,
    parameter [11:0] PARA_INT_VECTOR   = 12'h100,
    parameter bit    PARA_BIT_IMM      = 1'b1,
    parameter bit    PARA_COMPACT_REGS = 1'b0,
    parameter bit    PARA_MULTI_CYCLE  = 1'b0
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

  logic [31:0] reg_pc;
  logic [31:0] w_pc_plus_four;
  logic [31:0] w_pc_new;
  logic [31:0] w_jump_target;
  logic        w_jalr;
  logic [31:0] w_alu_out;
  logic [31:0] w_data_w;
  logic [31:0] w_imm;
  logic [31:0] w_mem_data;
  logic        w_dec_jump;
  /* verilator lint_off UNUSEDSIGNAL */
  logic        w_dec_hold;
  /* verilator lint_on UNUSEDSIGNAL */
  logic [31:0] w_data_r1;
  logic [31:0] w_data_r2;
  logic        w_br_eq;
  logic        w_mem_w;
  logic        w_mem_r;
  logic        w_a_sel;
  logic        w_b_sel;
  logic        w_reg_wen;
  logic [ 3:0] w_alu_sel;
  logic [ 4:0] w_imm_sel;
  logic [ 1:0] w_wb_sel;
  logic        w_biu_stall;
  logic        w_biu_busy;
  logic        reg_interrupt_meta;
  logic        reg_interrupt_sync;
  logic        reg_interrupt_sync_d;
  logic        w_interrupt_edge;
  logic        reg_interrupt_pending;
  logic        w_interrupt_take;
  logic [31:0] w_alu_in_a;
  logic [31:0] w_alu_in_b;
  logic [31:0] w_inst;
  logic [31:0] w_dec_a;
  logic [31:0] w_dec_b;
  logic [31:0] w_result;
  logic [31:0] w_store_data;
  logic [ 3:0] w_exec_alu_sel;
  logic [ 4:0] w_rd;
  logic [ 1:0] w_result_sel;
  logic        w_jump;
  logic        w_align_jump;
  logic        w_write_rd;
  logic        w_biu_read;
  logic        w_biu_write;
  logic        w_at_boundary;
  logic        w_complete;
  logic        w_retire;

  assign w_interrupt_edge = reg_interrupt_sync & ~reg_interrupt_sync_d;
  // Defer service until an in-flight APB instruction has retired.
  assign w_interrupt_take = w_at_boundary && !w_biu_busy && (reg_interrupt_pending || w_interrupt_edge);

  always_ff @(posedge i_clk) begin
    if (~i_rst_n) begin
      reg_interrupt_meta    <= 1'b0;
      reg_interrupt_sync    <= 1'b0;
      reg_interrupt_sync_d  <= 1'b0;
      reg_interrupt_pending <= 1'b0;
    end else begin
      reg_interrupt_meta    <= i_interrupt;
      reg_interrupt_sync    <= reg_interrupt_meta;
      reg_interrupt_sync_d  <= reg_interrupt_sync;
      if (w_interrupt_take) reg_interrupt_pending <= 1'b0;
      else if (w_interrupt_edge) reg_interrupt_pending <= 1'b1;
    end
  end

  assign w_dec_a = w_a_sel ? reg_pc : w_data_r1;
  assign w_dec_b = w_b_sel ? w_imm : w_data_r2;
  assign w_pc_plus_four = reg_pc + 32'd4;

  assign w_jump_target = w_align_jump ? {w_result[31:2], 2'b00} : w_result;
  assign w_pc_new = w_interrupt_take ? {20'b0, PARA_INT_VECTOR} :
                    w_jump ? w_jump_target : w_pc_plus_four;

  assign w_data_w = w_interrupt_take ? reg_pc :
                    (w_result_sel == 2'b01) ? w_result :
                    (w_result_sel == 2'b10) ? w_pc_plus_four : w_mem_data;
  assign w_retire = w_complete && !w_biu_stall && !w_interrupt_take;
  assign o_imem_addr = reg_pc;

  always_ff @(posedge i_clk) begin
    if (!i_rst_n) reg_pc <= PARA_RESET_VECTOR;
    else if (w_retire || w_interrupt_take) reg_pc <= w_pc_new;
  end

  if (PARA_MULTI_CYCLE) begin : g_multi_cycle
    typedef enum logic [1:0] {FETCH, DECODE, EXECUTE, COMPLETE} stage_t;
    stage_t reg_stage;
    logic [31:0] reg_inst;
    logic [31:0] reg_operand_a, reg_operand_b, reg_store_data, reg_result;
    logic [ 3:0] reg_alu_sel;
    logic [ 4:0] reg_rd;
    logic [ 1:0] reg_wb_sel;
    logic        reg_jump, reg_jalr, reg_reg_wen, reg_mem_r, reg_mem_w;

    assign w_at_boundary = reg_stage == FETCH;
    assign w_complete = reg_stage == COMPLETE;
    assign w_inst = reg_inst;
    assign w_alu_in_a = reg_operand_a;
    assign w_alu_in_b = reg_operand_b;
    assign w_exec_alu_sel = reg_alu_sel;
    assign w_result = reg_result;
    assign w_store_data = reg_store_data;
    assign w_rd = reg_rd;
    assign w_result_sel = reg_wb_sel;
    assign w_jump = reg_jump;
    assign w_align_jump = reg_jalr;
    assign w_write_rd = reg_reg_wen;
    assign w_biu_read = w_complete && reg_mem_r;
    assign w_biu_write = w_complete && reg_mem_w;

    // Only the stage needs reset. Each payload is written before a stage uses it.
    always_ff @(posedge i_clk) begin
      if (!i_rst_n) begin
        reg_stage <= FETCH;
      end else begin
        case (reg_stage)
          FETCH:   if (!w_interrupt_take) reg_stage <= DECODE;
          DECODE:  reg_stage <= EXECUTE;
          EXECUTE: reg_stage <= COMPLETE;
          COMPLETE: if (w_retire) reg_stage <= FETCH;
          default: reg_stage <= FETCH;
        endcase
      end
    end

    always_ff @(posedge i_clk) begin
      case (reg_stage)
        FETCH: reg_inst <= i_imem_data;
        DECODE: begin
          reg_operand_a <= w_dec_a;
          reg_operand_b <= w_dec_b;
          reg_store_data <= w_data_r2;
          reg_alu_sel <= w_alu_sel;
          reg_rd <= w_inst[11:7];
          reg_wb_sel <= w_wb_sel;
          reg_jump <= w_dec_jump;
          reg_jalr <= w_jalr;
          reg_reg_wen <= w_reg_wen;
          reg_mem_r <= w_mem_r;
          reg_mem_w <= w_mem_w;
        end
        EXECUTE: reg_result <= w_alu_out;
        default: begin end
      endcase
    end
  end else begin : g_single_cycle
    assign w_at_boundary = 1'b1;
    assign w_complete = 1'b1;
    assign w_inst = i_imem_data;
    assign w_alu_in_a = w_dec_a;
    assign w_alu_in_b = w_dec_b;
    assign w_exec_alu_sel = w_alu_sel;
    assign w_result = w_alu_out;
    assign w_store_data = w_data_r2;
    assign w_rd = w_inst[11:7];
    assign w_result_sel = w_wb_sel;
    assign w_jump = w_dec_jump;
    assign w_align_jump = w_jalr;
    assign w_write_rd = w_reg_wen;
    assign w_biu_read = w_mem_r;
    assign w_biu_write = w_mem_w;
  end

  m_vlsit_mrv_cpu_regfile #(.PARA_COMPACT_REGS(PARA_COMPACT_REGS)) u_regfile_0 (
      .i_clk    (i_clk),
      .i_rst_n  (i_rst_n),
      .i_rs_w   (w_interrupt_take ? 5'd1 : w_rd),
      .i_rs_r1  (w_inst[19:15]),
      .i_rs_r2  (w_inst[24:20]),
      .i_data_w (w_data_w),
      .i_reg_wen(w_interrupt_take || (w_retire && w_write_rd)),
      .o_data_r1(w_data_r1),
      .o_data_r2(w_data_r2)
  );

  m_vlsit_mrv_cpu_brcomp u_brcomp_0 (
      .i_data_a  (w_data_r1),
      .i_data_b  (w_data_r2),
      .o_br_equal(w_br_eq)
  );

  m_vlsit_mrv_cpu_ctrl #(
      .PARA_BIT_IMM     (PARA_BIT_IMM),
      .PARA_COMPACT_REGS(PARA_COMPACT_REGS)
  ) u_ctrl_0 (
      .i_inst     (w_inst),
      .i_br_eq    (w_br_eq),
      .i_biu_stall(1'b0),
      .o_imm_sel  (w_imm_sel),
      .o_alu_sel  (w_alu_sel),
      .o_pc_sel   ({w_dec_hold, w_dec_jump}),
      .o_jalr     (w_jalr),
      .o_reg_wen  (w_reg_wen),
      .o_a_sel    (w_a_sel),
      .o_b_sel    (w_b_sel),
      .o_mem_w    (w_mem_w),
      .o_mem_r    (w_mem_r),
      .o_wb_sel   (w_wb_sel)
  );

  m_vlsit_mrv_cpu_immgen u_immgen_0 (
      .i_instr(w_inst[31:7]),
      .i_sel  (w_imm_sel),
      .o_imm  (w_imm)
  );

  m_vlsit_mrv_cpu_alu #(.PARA_BIT_IMM(PARA_BIT_IMM)) u_alu_0 (
      .i_data_a(w_alu_in_a),
      .i_data_b(w_alu_in_b),
      .i_sel   (w_exec_alu_sel),
      .o_data  (w_alu_out)
  );

  m_vlsit_mrv_cpu_biu u_biu_0 (
      .i_clk    (i_clk),
      .i_rst_n  (i_rst_n),
      .i_addr   (w_result),
      .i_data_w (w_store_data),
      .o_data_r (w_mem_data),
      .i_mem_r  (w_biu_read && !w_interrupt_take),
      .i_mem_w  (w_biu_write && !w_interrupt_take),
      .o_paddr  (o_paddr),
      .o_pwdata (o_pwdata),
      .i_prdata (i_prdata),
      .o_pwrite (o_pwrite),
      .o_psel   (o_psel),
      .o_penable(o_penable),
      .i_pready (i_pready),
      .o_stall  (w_biu_stall),
      .o_busy   (w_biu_busy)
  );

endmodule
