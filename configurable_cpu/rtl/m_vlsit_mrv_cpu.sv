/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 | DEC-001, DEC-002, DEC-010, DEC-012, DEC-013.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu #(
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
    // Parameter Description: Elaborated ROM path.
    // Parameter values: 0 direct or 1 BIU.
    // Parameter unit: none.
    parameter bit PARA_FETCH_VIA_BIU = 1'b1,
    // Parameter Description: ROM read timing.
    // Parameter values: 0 combinational or 1 synchronous.
    // Parameter unit: none.
    parameter bit PARA_ROM_SYNC = 1'b0,
    // Parameter Description: External interrupt inputs.
    // Parameter values: 1 through 8.
    // Parameter unit: sources.
    parameter int unsigned PARA_IRQ_NUM = 4,
    // Parameter Description: Maximum interrupt nesting.
    // Parameter values: 1 through min(4, sources).
    // Parameter unit: handler frames.
    parameter int unsigned PARA_IRQ_NEST_DEPTH = 2,
    // Parameter Description: Timer countdown width.
    // Parameter values: 1 through 32.
    // Parameter unit: bits.
    parameter int unsigned PARA_TIMER_W = 20,
    // Parameter Description: Timer prescale period.
    // Parameter values: Positive, with 1 bypassing division.
    // Parameter unit: clock cycles.
    parameter int unsigned PARA_TIMER_DIV = 800,
    // Parameter Description: Timer interrupt enable.
    // Parameter values: 0 or 1.
    // Parameter unit: none.
    parameter bit PARA_TIMER_IRQ_EN = 1'b1,
    // The reference integration values are replaceable with the SoC address map.
    // Parameter Description: Start of ROM window.
    // Parameter values: Word-aligned.
    // Parameter unit: byte address.
    parameter logic [31:0] PARA_ROM_BASE = 32'b0,
    // Parameter Description: Size of ROM window.
    // Parameter values: Positive multiple of four.
    // Parameter unit: bytes.
    parameter logic [31:0] PARA_ROM_BYTES = 32'h0000_2000,
    // Parameter Description: Local CSR aperture.
    // Parameter values: 16-byte aligned.
    // Parameter unit: byte address.
    parameter logic [31:0] PARA_LOCAL_BASE = 32'h4000_0000,
    // Parameter Description: External APB protection.
    // Parameter values: Bit 2 is zero for data.
    // Parameter unit: none.
    parameter logic [2:0] PARA_APB_PPROT = 3'b001
) (
    input  wire   i_clk,
    input  wire   i_rst_n,
    input  wire   [PARA_IRQ_NUM-1:0] i_interrupt,
    output logic  [31:0] o_imem_addr,
    output logic  o_imem_req,
    input  wire   [31:0] i_imem_data,

    output logic  [31:0] o_paddr,
    output logic  [31:0] o_pwdata,
    output logic  [3:0] o_pstrb,
    output logic  [2:0] o_pprot,
    output logic  o_pwrite,
    output logic  o_psel,
    output logic  o_penable,
    input  wire   [31:0] i_prdata,
    input  wire   i_pready,
    input  wire   i_pslverr,
    output logic  o_fault
);
  localparam int unsigned LPARA_IRQ_SOURCES = PARA_IRQ_NUM + int'(PARA_TIMER_IRQ_EN);
  logic w_fetch_req, w_fetch_flush, w_inst_valid, w_inst_error;
  logic [31:0] w_fetch_addr, w_inst;
  logic w_biu_rom_req, w_biu_inst_valid, w_biu_inst_error;
  logic [31:0] w_biu_rom_addr, w_biu_inst;
  logic w_mem_req, w_mem_write, w_mem_done, w_mem_error, w_mem_apb_error;
  logic [31:0] w_mem_addr, w_mem_wdata, w_mem_rdata;
  logic w_timer_expired;
  logic [3:0] w_irq_floor;
  logic [2:0] w_irq_depth;

  // Elaboration severity tasks in an active generate block fail before simulation.
  if ((!PARA_MULTI_CYCLE && PARA_ROM_SYNC) ||
      (PARA_MULTI_CYCLE && (PARA_MULTI_CYCLES < 2 || PARA_MULTI_CYCLES > 4))) begin : g_bad_schedule
    $error("MRV-CPU: ROM macro requires multi-cycle; valid multi-cycle counts are 2, 3 and 4");
  end
  if ((PARA_IRQ_NUM < 1) || (PARA_IRQ_NUM > 8) ||
      (PARA_IRQ_NEST_DEPTH < 1) || (PARA_IRQ_NEST_DEPTH > 4) ||
      (PARA_IRQ_NEST_DEPTH > LPARA_IRQ_SOURCES) ||
      (PARA_TIMER_W < 1) || (PARA_TIMER_W > 32) || (PARA_TIMER_DIV < 1)) begin : g_bad_peripheral
    $error("MRV-CPU: invalid interrupt count, nesting depth or timer parameters");
  end
  if ((PARA_ROM_BASE[1:0] != 2'b00) || (PARA_ROM_BYTES[1:0] != 2'b00) ||
      (PARA_ROM_BYTES == 0) || (PARA_LOCAL_BASE[3:0] != 4'b0) ||
      (PARA_RESET_VECTOR[1:0] != 2'b00) || (PARA_INT_VECTOR[1:0] != 2'b00) ||
      (PARA_RESET_VECTOR < PARA_ROM_BASE) ||
      ((PARA_RESET_VECTOR - PARA_ROM_BASE) >= PARA_ROM_BYTES) ||
      (PARA_APB_PPROT[2] != 1'b0)) begin : g_bad_map
    $error("MRV-CPU: invalid ROM map, boot address, local alignment or APB attributes");
  end

  if (PARA_FETCH_VIA_BIU) begin : g_fetch_biu
    assign o_imem_req = w_biu_rom_req;
    assign o_imem_addr = w_biu_rom_addr;
    assign w_inst = w_biu_inst;
    assign w_inst_valid = w_biu_inst_valid;
    assign w_inst_error = w_biu_inst_error;
  end else begin : g_fetch_direct
    m_vlsit_mrv_cpu_imem #(
        .PARA_ROM_SYNC(PARA_ROM_SYNC), .PARA_ROM_BASE(PARA_ROM_BASE),
        .PARA_ROM_BYTES(PARA_ROM_BYTES)
    ) u_imem (
        .i_clk(i_clk), .i_rst_n(i_rst_n), .i_req(w_fetch_req), .i_flush(w_fetch_flush),
        .i_addr(w_fetch_addr), .i_rom_data(i_imem_data), .o_rom_req(o_imem_req),
        .o_rom_addr(o_imem_addr), .o_inst(w_inst), .o_inst_valid(w_inst_valid),
        .o_inst_error(w_inst_error)
    );
  end

  m_vlsit_mrv_cpu_core #(
      .PARA_RESET_VECTOR(PARA_RESET_VECTOR), .PARA_INT_VECTOR(PARA_INT_VECTOR),
      .PARA_MULTI_CYCLE(PARA_MULTI_CYCLE), .PARA_MULTI_CYCLES(PARA_MULTI_CYCLES),
      .PARA_IRQ_NUM(PARA_IRQ_NUM), .PARA_IRQ_NEST_DEPTH(PARA_IRQ_NEST_DEPTH),
      .PARA_TIMER_IRQ_EN(PARA_TIMER_IRQ_EN)
  ) u_core (
      .i_clk(i_clk), .i_rst_n(i_rst_n), .i_interrupt(i_interrupt),
      .i_irq_floor(w_irq_floor), .i_irq_depth(w_irq_depth), .i_timer_expired(w_timer_expired),
      .o_imem_req(w_fetch_req), .o_imem_flush(w_fetch_flush), .o_imem_addr(w_fetch_addr),
      .i_inst_data(w_inst), .i_inst_valid(w_inst_valid), .i_inst_error(w_inst_error),
      .o_mem_req(w_mem_req), .o_mem_write(w_mem_write), .o_mem_addr(w_mem_addr),
      .o_mem_data(w_mem_wdata), .i_mem_done(w_mem_done), .i_mem_error(w_mem_error),
      .i_mem_apb_error(w_mem_apb_error), .i_mem_data(w_mem_rdata), .o_fault(o_fault)
  );

  m_vlsit_mrv_cpu_biu #(
      .PARA_FETCH_VIA_BIU(PARA_FETCH_VIA_BIU), .PARA_ROM_SYNC(PARA_ROM_SYNC),
      .PARA_ROM_BASE(PARA_ROM_BASE), .PARA_ROM_BYTES(PARA_ROM_BYTES),
      .PARA_LOCAL_BASE(PARA_LOCAL_BASE), .PARA_APB_PPROT(PARA_APB_PPROT),
      .PARA_TIMER_W(PARA_TIMER_W), .PARA_TIMER_DIV(PARA_TIMER_DIV),
      .PARA_IRQ_NEST_DEPTH(PARA_IRQ_NEST_DEPTH), .PARA_IRQ_SOURCES(LPARA_IRQ_SOURCES)
  ) u_biu (
      .i_clk(i_clk), .i_rst_n(i_rst_n),
      .i_fetch_req(w_fetch_req), .i_fetch_flush(w_fetch_flush),
      .i_fetch_addr(w_fetch_addr), .i_rom_data(i_imem_data),
      .o_rom_req(w_biu_rom_req), .o_rom_addr(w_biu_rom_addr),
      .o_inst(w_biu_inst), .o_inst_valid(w_biu_inst_valid), .o_inst_error(w_biu_inst_error),
      .i_mem_req(w_mem_req), .i_mem_write(w_mem_write), .i_mem_addr(w_mem_addr),
      .i_mem_data(w_mem_wdata), .o_mem_done(w_mem_done), .o_mem_error(w_mem_error),
      .o_mem_apb_error(w_mem_apb_error), .o_mem_data(w_mem_rdata),
      .o_timer_expired(w_timer_expired), .o_irq_floor(w_irq_floor), .o_irq_depth(w_irq_depth),
      .o_psel(o_psel), .o_penable(o_penable), .o_pwrite(o_pwrite),
      .o_paddr(o_paddr), .o_pwdata(o_pwdata), .o_pstrb(o_pstrb), .o_pprot(o_pprot),
      .i_pready(i_pready), .i_pslverr(i_pslverr), .i_prdata(i_prdata)
  );
endmodule
