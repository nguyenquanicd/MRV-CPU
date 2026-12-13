/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 | DEC-001, DEC-002, DEC-009, DEC-011.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_core #(
    // Parameter Description: Reset entry address.
    // Parameter values: Word-aligned and mapped.
    // Parameter unit: byte address.
    parameter logic [31:0] PARA_RESET_VECTOR = 32'h0000_1000,
    // Parameter Description: Initial mtvec.BASE.
    // Parameter values: Word-aligned.
    // Parameter unit: byte address.
    parameter logic [11:0] PARA_INT_VECTOR = 12'h100,
    // Parameter Description: Execution schedule.
    // Parameter values: 0 single-cycle or 1 multi-cycle.
    // Parameter unit: none.
    parameter bit PARA_MULTI_CYCLE = 1'b0,
    // Parameter Description: Base stage count.
    // Parameter values: 2, 3, or 4 in multi-cycle.
    // Parameter unit: clock cycles.
    parameter int unsigned PARA_MULTI_CYCLES = 4,
    // Parameter Description: External interrupt inputs.
    // Parameter values: 1 through 8.
    // Parameter unit: sources.
    parameter int unsigned PARA_IRQ_NUM = 4,
    // Parameter Description: Maximum interrupt nesting.
    // Parameter values: 1 through min(4, sources).
    // Parameter unit: handler frames.
    parameter int unsigned PARA_IRQ_NEST_DEPTH = 2,
    // Parameter Description: Timer interrupt enable.
    // Parameter values: 0 or 1.
    // Parameter unit: none.
    parameter bit PARA_TIMER_IRQ_EN = 1'b1
) (
    input  wire   i_clk,
    input  wire   i_rst_n,
    input  wire   [PARA_IRQ_NUM-1:0] i_interrupt,
    input  wire   [3:0] i_irq_floor,
    input  wire   [2:0] i_irq_depth,
    input  wire   i_timer_expired,
    output logic  o_imem_req,
    output logic  o_imem_flush,
    output logic  [31:0] o_imem_addr,
    input  wire   [31:0] i_inst_data,
    input  wire   i_inst_valid,
    input  wire   i_inst_error,
    output logic  o_mem_req,
    output logic  o_mem_write,
    output logic  [31:0] o_mem_addr,
    output logic  [31:0] o_mem_data,
    input  wire   i_mem_done,
    input  wire   i_mem_error,
    input  wire   i_mem_apb_error,
    input  wire   [31:0] i_mem_data,
    output logic  o_fault
);
  import mrv_cpu_pkg::*;
  localparam int unsigned LPARA_IRQ_SOURCES = PARA_IRQ_NUM + int'(PARA_TIMER_IRQ_EN);
  localparam logic [11:0] LPARA_MSTATUS = 12'h300;
  localparam logic [11:0] LPARA_MIE = 12'h304;
  localparam logic [11:0] LPARA_MTVEC = 12'h305;
  localparam logic [11:0] LPARA_MSCRATCH = 12'h340;
  localparam logic [11:0] LPARA_MEPC = 12'h341;
  localparam logic [11:0] LPARA_MCAUSE = 12'h342;
  localparam logic [11:0] LPARA_MTVAL = 12'h343;
  localparam logic [11:0] LPARA_MIP = 12'h344;

  logic [31:0] reg_pc, reg_mtvec, reg_mscratch, reg_mepc, reg_mcause, reg_mtval;
  logic [LPARA_IRQ_SOURCES-1:0] reg_irq_enable;
  logic reg_mie, reg_mpie, reg_parked;
  (* async_reg = "true" *) logic [PARA_IRQ_NUM-1:0] reg_irq_meta, reg_irq_sync;
  logic [PARA_IRQ_NUM-1:0] reg_irq_history, reg_irq_pending;
  logic [LPARA_IRQ_SOURCES-1:0] w_irq_raw, w_irq_window, w_irq_eligible, w_irq_onehot;
  logic [4:0] w_irq_cause;
  logic w_irq_take;

  logic [31:0] w_decode_word, w_imm, w_a, w_b, w_alu, w_alu_a, w_csr_read;
  logic [2:0] w_imm_format;
  logic w_equal, w_csr_legal, w_branch_taken, w_jump;
  logic w_at_front, w_at_retire, w_fetch_accept, w_exec_valid;
  logic w_commit, w_finish, w_mem_access, w_fetch_trap, w_exec_trap, w_local_trap;
  logic reg_mem_active, reg_mem_load;
  logic [3:0] reg_mem_rd;
  logic [31:0] reg_mem_addr;
  mrv_op_t w_decode_op;
  mrv_decode_t w_decoded, w_dec;
  mrv_execute_t w_executed, w_ex;

  assign o_imem_addr = reg_pc;
  assign w_irq_take = i_rst_n && !o_fault && !reg_parked && !reg_mem_active &&
                      w_at_front && reg_mie && (|w_irq_eligible);
  assign o_imem_flush = w_irq_take;
  assign o_imem_req = i_rst_n && !o_fault && !reg_parked && !reg_mem_active &&
                      w_at_front && !w_irq_take;
  assign w_fetch_accept = o_imem_req && i_inst_valid;
  assign w_fetch_trap = w_fetch_accept && i_inst_error;

  if (PARA_TIMER_IRQ_EN) begin : g_timer_irq
    assign w_irq_raw = {i_timer_expired, reg_irq_pending};
  end else begin : g_no_timer_irq
    assign w_irq_raw = reg_irq_pending;
  end

  for (genvar g_irq = 0; g_irq < LPARA_IRQ_SOURCES; g_irq++) begin : g_priority
    localparam logic [3:0] LPARA_PRIORITY = 4'(LPARA_IRQ_SOURCES - g_irq);
    assign w_irq_window[g_irq] = w_irq_raw[g_irq] &&
                                (i_irq_depth < 3'(PARA_IRQ_NEST_DEPTH)) &&
                                (LPARA_PRIORITY > i_irq_floor);
    assign w_irq_eligible[g_irq] = w_irq_window[g_irq] && reg_irq_enable[g_irq];
    if (g_irq == 0) begin : g_first
      assign w_irq_onehot[g_irq] = w_irq_eligible[g_irq];
    end else begin : g_lower
      assign w_irq_onehot[g_irq] = w_irq_eligible[g_irq] && !(|w_irq_eligible[g_irq-1:0]);
    end
  end

  always_comb begin
    w_irq_cause = 5'd16;
    for (int idx = 1; idx < LPARA_IRQ_SOURCES; idx++) begin
      if (w_irq_onehot[idx]) w_irq_cause = 5'(16 + idx);
    end
  end

  always_ff @(posedge i_clk) begin
    if (!i_rst_n) begin
      reg_irq_meta <= '0;
      reg_irq_sync <= '0;
      reg_irq_history <= '0;
      reg_irq_pending <= '0;
    end else begin
      reg_irq_meta <= i_interrupt;
      reg_irq_sync <= reg_irq_meta;
      reg_irq_history <= reg_irq_sync;
      reg_irq_pending <=
          (reg_irq_pending & ~(w_irq_onehot[PARA_IRQ_NUM-1:0] & {PARA_IRQ_NUM{w_irq_take}})) |
          (reg_irq_sync & ~reg_irq_history);
    end
  end

  m_vlsit_mrv_cpu_ctrl u_ctrl (.i_inst(w_decode_word), .o_op(w_decode_op),
                               .o_imm_format(w_imm_format));
  m_vlsit_mrv_cpu_immgen u_imm (.i_inst(w_decode_word), .i_format(w_imm_format), .o_imm(w_imm));
  m_vlsit_mrv_cpu_regfile u_regfile (
      .i_clk(i_clk), .i_rst_n(i_rst_n), .i_rs1(w_decode_word[18:15]),
      .i_rs2(w_decode_word[23:20]), .i_rd(reg_mem_active ? reg_mem_rd : w_ex.rd),
      .i_write(w_commit && (reg_mem_active ? reg_mem_load : w_ex.write_rd)),
      .i_data(reg_mem_active ? i_mem_data : w_ex.value), .o_a(w_a), .o_b(w_b)
  );
  assign w_alu_a = (w_dec.op == ENUM_OP_BEQ || w_dec.op == ENUM_OP_BNE ||
                    w_dec.op == ENUM_OP_JAL) ? reg_pc : w_dec.a;
  m_vlsit_mrv_cpu_alu u_alu (
      .i_op(w_dec.op), .i_a(w_alu_a), .i_imm(w_dec.imm), .o_value(w_alu)
  );
  m_vlsit_mrv_cpu_brcomp u_compare (.i_a(w_dec.a), .i_b(w_dec.b), .o_equal(w_equal));

  always_comb begin
    w_decoded.op = w_decode_op;
    w_decoded.a = w_a;
    w_decoded.b = w_b;
    w_decoded.imm = w_imm;
    w_decoded.rd = w_decode_word[10:7];
    w_decoded.csr = w_decode_word[31:20];
    w_decoded.csr_write = (w_decode_op == ENUM_OP_CSRRW) || (w_decode_word[19:15] != 5'd0);
    w_decoded.instruction = w_decode_word;
  end

  // The Core allocates one fetch slot. No branch has a speculative successor.
  // Only admission of an interrupt can cancel the current ROM response.
  if (PARA_MULTI_CYCLE) begin : g_multi
    typedef enum logic [1:0] {
      ENUM_ST_FETCH = 2'd0, ENUM_ST_DECODE = 2'd1,
      ENUM_ST_EXECUTE = 2'd2, ENUM_ST_COMMIT = 2'd3
    } core_state_t;
    core_state_t reg_state;
    mrv_decode_t reg_dec;
    assign w_at_front = (reg_state == ENUM_ST_FETCH);

    if (PARA_MULTI_CYCLES == 2) begin : g_fetch_decode
      assign w_decode_word = i_inst_data;
      always_ff @(posedge i_clk) begin
        if (i_rst_n && w_fetch_accept && !i_inst_error) reg_dec <= w_decoded;
      end
    end else begin : g_split_decode
      logic [31:0] reg_instruction;
      assign w_decode_word = reg_instruction;
      always_ff @(posedge i_clk) begin
        if (i_rst_n && w_fetch_accept && !i_inst_error) reg_instruction <= i_inst_data;
        if (i_rst_n && (reg_state == ENUM_ST_DECODE)) reg_dec <= w_decoded;
      end
    end
    assign w_dec = reg_dec;

    if (PARA_MULTI_CYCLES == 4) begin : g_split_commit
      mrv_execute_t reg_ex;
      assign w_at_retire = (reg_state == ENUM_ST_COMMIT);
      assign w_ex = reg_ex;
      always_ff @(posedge i_clk) begin
        if (i_rst_n && (reg_state == ENUM_ST_EXECUTE)) reg_ex <= w_executed;
      end
    end else begin : g_combined_commit
      assign w_at_retire = (reg_state == ENUM_ST_EXECUTE);
      assign w_ex = w_executed;
    end

    always_ff @(posedge i_clk) begin
      if (!i_rst_n) reg_state <= ENUM_ST_FETCH;
      else begin
        case (reg_state)
          ENUM_ST_FETCH: if (w_fetch_accept && !i_inst_error)
            reg_state <= (PARA_MULTI_CYCLES == 2) ? ENUM_ST_EXECUTE : ENUM_ST_DECODE;
          ENUM_ST_DECODE: reg_state <= ENUM_ST_EXECUTE;
          ENUM_ST_EXECUTE: begin
            if (PARA_MULTI_CYCLES == 4) reg_state <= ENUM_ST_COMMIT;
            else if (w_finish) reg_state <= ENUM_ST_FETCH;
          end
          ENUM_ST_COMMIT: if (w_finish) reg_state <= ENUM_ST_FETCH;
          default: reg_state <= ENUM_ST_FETCH;
        endcase
      end
    end
  end else begin : g_single
    assign w_at_front = 1'b1;
    assign w_at_retire = w_fetch_accept && !i_inst_error;
    assign w_decode_word = i_inst_data;
    assign w_dec = w_decoded;
    assign w_ex = w_executed;
  end

  always_comb begin
    w_csr_read = '0;
    w_csr_legal = 1'b1;
    case (w_dec.csr)
      LPARA_MSTATUS: begin
        w_csr_read[12:11] = 2'b11;
        w_csr_read[7] = reg_mpie;
        w_csr_read[3] = reg_mie;
      end
      LPARA_MIE: w_csr_read[16+:LPARA_IRQ_SOURCES] = reg_irq_enable;
      LPARA_MTVEC: w_csr_read = reg_mtvec;
      LPARA_MSCRATCH: w_csr_read = reg_mscratch;
      LPARA_MEPC: w_csr_read = reg_mepc;
      LPARA_MCAUSE: w_csr_read = reg_mcause;
      LPARA_MTVAL: w_csr_read = reg_mtval;
      LPARA_MIP: w_csr_read[16+:LPARA_IRQ_SOURCES] = w_irq_window;
      default: w_csr_legal = 1'b0;
    endcase
  end

  assign w_branch_taken = ((w_dec.op == ENUM_OP_BEQ) && w_equal) ||
                          ((w_dec.op == ENUM_OP_BNE) && !w_equal);
  assign w_jump = (w_dec.op == ENUM_OP_JAL) || (w_dec.op == ENUM_OP_JALR);

  always_comb begin
    w_executed = '0;
    w_executed.op = w_dec.op;
    w_executed.value = w_alu;
    w_executed.store_data = w_dec.b;
    w_executed.next_pc = reg_pc + 32'd4;
    w_executed.rd = w_dec.rd;
    w_executed.csr = w_dec.csr;

    case (w_dec.op)
      ENUM_OP_LUI, ENUM_OP_ADDI, ENUM_OP_BSETI, ENUM_OP_BCLRI, ENUM_OP_BEXTI:
        w_executed.write_rd = 1'b1;
      ENUM_OP_BEQ, ENUM_OP_BNE, ENUM_OP_JAL, ENUM_OP_JALR: begin
        if (w_branch_taken || w_jump) begin
          w_executed.next_pc = w_alu;
          if (w_dec.op == ENUM_OP_JALR) w_executed.next_pc[0] = 1'b0;
          w_executed.trap = (w_executed.next_pc[1:0] != 2'b00);
          w_executed.trap_value = w_executed.next_pc;
          w_executed.value = reg_pc + 32'd4;
          w_executed.write_rd = w_jump;
        end
      end
      ENUM_OP_LW, ENUM_OP_SW: begin
        w_executed.trap = (w_alu[1:0] != 2'b00);
        w_executed.cause = (w_dec.op == ENUM_OP_LW) ? 4'd4 : 4'd6;
        w_executed.trap_value = w_alu;
      end
      ENUM_OP_CSRRW, ENUM_OP_CSRRS, ENUM_OP_CSRRC: begin
        w_executed.trap = !w_csr_legal;
        w_executed.cause = 4'd2;
        w_executed.trap_value = w_dec.instruction;
        w_executed.value = w_csr_read;
        w_executed.write_rd = 1'b1;
        w_executed.csr_write = w_dec.csr_write;
        case (w_dec.op)
          ENUM_OP_CSRRS: w_executed.csr_value = w_csr_read | w_dec.a;
          ENUM_OP_CSRRC: w_executed.csr_value = w_csr_read & ~w_dec.a;
          default: w_executed.csr_value = w_dec.a;
        endcase
      end
      ENUM_OP_MRET: w_executed.next_pc = reg_mepc;
      ENUM_OP_WFI: ;
      default: begin
        w_executed.trap = 1'b1;
        w_executed.cause = 4'd2;
        w_executed.trap_value = w_dec.instruction;
      end
    endcase
  end

  assign w_mem_access = (w_ex.op == ENUM_OP_LW) || (w_ex.op == ENUM_OP_SW);
  assign w_exec_valid = i_rst_n && w_at_retire && !reg_mem_active && !o_fault;
  assign w_exec_trap = w_exec_valid && w_ex.trap;
  assign w_local_trap = i_rst_n && reg_mem_active && i_mem_done && i_mem_error;
  assign o_mem_req = w_exec_valid && !w_ex.trap && w_mem_access;
  assign o_mem_write = (w_ex.op == ENUM_OP_SW);
  assign o_mem_addr = w_ex.value;
  assign o_mem_data = w_ex.store_data;
  assign w_commit = i_rst_n && !o_fault &&
                    ((w_exec_valid && !w_ex.trap && !w_mem_access) ||
                     (reg_mem_active && i_mem_done && !i_mem_error && !i_mem_apb_error));
  assign w_finish = w_commit || w_exec_trap || (reg_mem_active && i_mem_done);

  always_ff @(posedge i_clk) begin
    if (!i_rst_n) begin
      reg_pc <= PARA_RESET_VECTOR;
      reg_mtvec <= {20'b0, PARA_INT_VECTOR[11:2], 2'b00};
      reg_mie <= 1'b0;
      reg_mpie <= 1'b0;
      reg_irq_enable <= '0;
      reg_mepc <= '0;
      reg_mcause <= '0;
      reg_mtval <= '0;
      reg_mscratch <= '0;
      reg_parked <= 1'b0;
      reg_mem_active <= 1'b0;
      reg_mem_load <= 1'b0;
      reg_mem_rd <= '0;
      reg_mem_addr <= '0;
      o_fault <= 1'b0;
    end else if (!o_fault) begin
      if (o_mem_req) begin
        reg_mem_active <= 1'b1;
        reg_mem_load <= !o_mem_write;
        reg_mem_rd <= w_ex.rd;
        reg_mem_addr <= o_mem_addr;
      end else if (i_mem_done) begin
        reg_mem_active <= 1'b0;
      end

      if (reg_parked && (|(w_irq_raw & reg_irq_enable))) reg_parked <= 1'b0;

      if (reg_mem_active && i_mem_done && i_mem_apb_error) begin
        o_fault <= 1'b1;
      end else if (w_irq_take || w_fetch_trap || w_exec_trap || w_local_trap) begin
        reg_mepc <= reg_pc;
        reg_mpie <= reg_mie;
        reg_mie <= 1'b0;
        reg_pc <= {reg_mtvec[31:2], 2'b00} +
                  ((w_irq_take && reg_mtvec[0]) ? {25'b0, w_irq_cause, 2'b00} : 32'b0);
        case (1'b1)
          w_irq_take: begin
            reg_mcause <= {1'b1, 26'b0, w_irq_cause};
            reg_mtval <= '0;
          end
          w_fetch_trap: begin
            reg_mcause <= (reg_pc[1:0] == 2'b00) ? 32'd1 : 32'd0;
            reg_mtval <= reg_pc;
          end
          w_local_trap: begin
            reg_mcause <= reg_mem_load ? 32'd5 : 32'd7;
            reg_mtval <= reg_mem_addr;
          end
          default: begin
            reg_mcause <= {28'b0, w_ex.cause};
            reg_mtval <= w_ex.trap_value;
          end
        endcase
      end else if (w_commit) begin
        reg_pc <= reg_mem_active ? (reg_pc + 32'd4) : w_ex.next_pc;
        if (!reg_mem_active) begin
          if (w_ex.op == ENUM_OP_WFI) reg_parked <= 1'b1;
          if (w_ex.op == ENUM_OP_MRET) begin
            reg_mie <= reg_mpie;
            reg_mpie <= 1'b1;
          end else if (w_ex.csr_write) begin
            case (w_ex.csr)
              LPARA_MSTATUS: begin
                reg_mie <= w_ex.csr_value[3];
                reg_mpie <= w_ex.csr_value[7];
              end
              LPARA_MIE: reg_irq_enable <= w_ex.csr_value[16+:LPARA_IRQ_SOURCES];
              LPARA_MTVEC: reg_mtvec <= {w_ex.csr_value[31:2],
                                          (w_ex.csr_value[1:0] == 2'b01) ? 2'b01 : 2'b00};
              LPARA_MSCRATCH: reg_mscratch <= w_ex.csr_value;
              LPARA_MEPC: reg_mepc <= {w_ex.csr_value[31:2], 2'b00};
              LPARA_MCAUSE: reg_mcause <= w_ex.csr_value;
              LPARA_MTVAL: reg_mtval <= w_ex.csr_value;
              // MIP reports hardware-owned pending bits.
              default: ;
            endcase
          end
        end
      end
    end
  end
endmodule
