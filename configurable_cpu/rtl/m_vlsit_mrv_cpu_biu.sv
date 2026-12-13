/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-13
 * Description  : MRV-CPU contributors | HDS v0.8 | DEC-002, DEC-005, DEC-008, DEC-010, DEC-013.
 */
`timescale 1ns/1ps

module m_vlsit_mrv_cpu_biu #(
    // Parameter Description: Elaborated ROM path.
    // Parameter values: 0 direct or 1 BIU.
    // Parameter unit: none.
    parameter bit PARA_FETCH_VIA_BIU = 1'b1,
    // Parameter Description: ROM read timing.
    // Parameter values: 0 combinational or 1 synchronous.
    // Parameter unit: none.
    parameter bit PARA_ROM_SYNC = 1'b0,
    // Parameter Description: Start of ROM window.
    // Parameter values: Word-aligned.
    // Parameter unit: byte address.
    parameter logic [31:0] PARA_ROM_BASE = '0,
    // Parameter Description: Size of ROM window.
    // Parameter values: Positive multiple of four.
    // Parameter unit: bytes.
    parameter logic [31:0] PARA_ROM_BYTES = 32'h2000,
    // Parameter Description: Local CSR aperture.
    // Parameter values: 16-byte aligned.
    // Parameter unit: byte address.
    parameter logic [31:0] PARA_LOCAL_BASE = 32'h4000_0000,
    // Parameter Description: External APB protection.
    // Parameter values: Bit 2 is zero for data.
    // Parameter unit: none.
    parameter logic [2:0] PARA_APB_PPROT = 3'b001,
    // Parameter Description: Timer countdown width.
    // Parameter values: 1 through 32.
    // Parameter unit: bits.
    parameter int unsigned PARA_TIMER_W = 20,
    // Parameter Description: Timer prescale period.
    // Parameter values: Positive, with 1 bypassing division.
    // Parameter unit: clock cycles.
    parameter int unsigned PARA_TIMER_DIV = 800,
    // Parameter Description: Maximum interrupt nesting.
    // Parameter values: 1 through min(4, sources).
    // Parameter unit: handler frames.
    parameter int unsigned PARA_IRQ_NEST_DEPTH = 2,
    // Parameter Description: All interrupt sources including timer.
    // Parameter values: 1 through 9.
    // Parameter unit: sources.
    parameter int unsigned PARA_IRQ_SOURCES = 5
) (
    input  wire   i_clk,
    input  wire   i_rst_n,
    input  wire   i_fetch_req,
    input  wire   i_fetch_flush,
    input  wire   [31:0] i_fetch_addr,
    input  wire   [31:0] i_rom_data,
    output logic  o_rom_req,
    output logic  [31:0] o_rom_addr,
    output logic  [31:0] o_inst,
    output logic  o_inst_valid,
    output logic  o_inst_error,

    input  wire   i_mem_req,
    input  wire   i_mem_write,
    input  wire   [31:0] i_mem_addr,
    input  wire   [31:0] i_mem_data,
    output logic  o_mem_done,
    output logic  o_mem_error,
    output logic  o_mem_apb_error,
    output logic  [31:0] o_mem_data,
    output logic  o_timer_expired,
    output logic  [3:0] o_irq_floor,
    output logic  [2:0] o_irq_depth,

    output logic  o_psel,
    output logic  o_penable,
    output logic  o_pwrite,
    output logic  [31:0] o_paddr,
    output logic  [31:0] o_pwdata,
    output logic  [3:0] o_pstrb,
    output logic  [2:0] o_pprot,
    input  wire   i_pready,
    input  wire   i_pslverr,
    input  wire   [31:0] i_prdata
);
  typedef enum logic [1:0] {
    ENUM_ST_IDLE = 2'd0, ENUM_ST_SETUP = 2'd1, ENUM_ST_ACCESS = 2'd2
  } apb_state_t;
  localparam logic [31:0] LPARA_CSR_VERSION = 32'h0001_0000;
  apb_state_t reg_state, w_next_state;

  logic reg_csr_rst_n;
  logic [31:0] reg_addr, reg_wdata;
  logic reg_write;
  logic w_local, w_local_invalid, w_local_select, w_local_ready, w_local_error;
  logic [31:0] w_local_data, w_ticks;
  logic [15:0] w_ver_major, w_ver_minor;
  logic w_busy, w_timer_command, w_complete;

  if (PARA_FETCH_VIA_BIU) begin : g_rom_lane
    m_vlsit_mrv_cpu_imem #(
        .PARA_ROM_SYNC(PARA_ROM_SYNC), .PARA_ROM_BASE(PARA_ROM_BASE),
        .PARA_ROM_BYTES(PARA_ROM_BYTES)
    ) u_imem (
        .i_clk(i_clk), .i_rst_n(i_rst_n), .i_req(i_fetch_req), .i_flush(i_fetch_flush),
        .i_addr(i_fetch_addr), .i_rom_data(i_rom_data), .o_rom_req(o_rom_req),
        .o_rom_addr(o_rom_addr), .o_inst(o_inst), .o_inst_valid(o_inst_valid),
        .o_inst_error(o_inst_error)
    );
  end else begin : g_no_rom_lane
    assign {o_rom_req, o_rom_addr, o_inst, o_inst_valid, o_inst_error} = '0;
  end

  assign w_local = (reg_addr[31:4] == PARA_LOCAL_BASE[31:4]);
  always_comb begin
    w_local_invalid = 1'b1;
    case (reg_addr[3:0])
      4'h0, 4'h8: w_local_invalid = reg_write;
      4'h4: w_local_invalid = !reg_write;
      4'hc: w_local_invalid = reg_write &&
                             ((reg_wdata[3:0] > 4'(PARA_IRQ_SOURCES)) ||
                              (reg_wdata[6:4] > 3'(PARA_IRQ_NEST_DEPTH)));
      default: ;
    endcase
  end

  assign o_psel = (reg_state != ENUM_ST_IDLE) && !w_local;
  assign o_penable = (reg_state == ENUM_ST_ACCESS) && !w_local;
  assign o_paddr = reg_addr;
  assign o_pwdata = reg_wdata;
  assign o_pwrite = reg_write;
  assign o_pstrb = (o_psel && reg_write) ? 4'hf : 4'h0;
  assign o_pprot = PARA_APB_PPROT;

  assign w_local_select = i_rst_n && w_local && !w_local_invalid &&
                          (reg_state != ENUM_ST_IDLE);
  assign w_complete = (reg_state == ENUM_ST_ACCESS) &&
                      (w_local ? (w_local_invalid || w_local_ready) : i_pready);
  assign w_timer_command = i_rst_n && w_local_select && w_complete &&
                           !w_local_error && reg_write && (reg_addr[3:0] == 4'h4);

  always_comb begin
    w_next_state = reg_state;
    case (reg_state)
      ENUM_ST_IDLE: if (i_mem_req && !o_mem_done) w_next_state = ENUM_ST_SETUP;
      ENUM_ST_SETUP: w_next_state = ENUM_ST_ACCESS;
      ENUM_ST_ACCESS: if (w_complete) w_next_state = ENUM_ST_IDLE;
      default: w_next_state = ENUM_ST_IDLE;
    endcase
  end

  // The generated same-clock CSR view uses an asynchronous reset pin.
  // Its driver changes only at a sampled CPU reset edge.
  always_ff @(posedge i_clk) begin
    reg_csr_rst_n <= i_rst_n;
    if (!i_rst_n) reg_state <= ENUM_ST_IDLE;
    else reg_state <= w_next_state;
  end

  always_ff @(posedge i_clk) begin
    if (!i_rst_n) begin
      reg_addr <= '0;
      reg_wdata <= '0;
      reg_write <= 1'b0;
      o_mem_done <= 1'b0;
      o_mem_error <= 1'b0;
      o_mem_apb_error <= 1'b0;
      o_mem_data <= '0;
    end else begin
      o_mem_done <= w_complete;
      if ((reg_state == ENUM_ST_IDLE) && (w_next_state == ENUM_ST_SETUP)) begin
        reg_addr <= i_mem_addr;
        reg_wdata <= i_mem_data;
        reg_write <= i_mem_write;
      end
      if (w_complete) begin
        o_mem_error <= w_local && (w_local_invalid || w_local_error);
        o_mem_apb_error <= !w_local && i_pslverr;
        o_mem_data <= w_local ? w_local_data : i_prdata;
      end
    end
  end

  m_vlsit_tie #(.PARA_W(16), .PARA_VALUE(LPARA_CSR_VERSION[31:16])) u_ver_major (
      .o_tie(w_ver_major)
  );
  m_vlsit_tie #(.PARA_W(16), .PARA_VALUE(LPARA_CSR_VERSION[15:0])) u_ver_minor (
      .o_tie(w_ver_minor)
  );

  m_vlsit_csr_mrv_cpu #(.PARA_ASYNCHRONOUS(0)) u_csr (
      .i_clk_apb(i_clk), .i_rst_n_apb(reg_csr_rst_n),
      .i_clk_reg(i_clk), .i_rst_n_reg(reg_csr_rst_n),
      .i_apb_psel(w_local_select), .i_apb_penable(reg_state == ENUM_ST_ACCESS),
      .i_apb_pwrite(reg_write), .i_apb_paddr({12'b0, reg_addr[3:0]}),
      .i_apb_pwdata(reg_wdata), .i_apb_pstrb(reg_write ? 4'hf : 4'h0),
      .i_apb_pprot(PARA_APB_PPROT), .o_apb_pready(w_local_ready),
      .o_apb_pslverr(w_local_error), .o_apb_prdata(w_local_data),
      .i_protect_en(1'b0), .i_slverr_en(1'b1),
      .i_mrv_version_ver_major(w_ver_major), .i_mrv_version_ver_minor(w_ver_minor),
      .o_mrv_tmr_cmd_ticks(w_ticks), .i_hw_clr_mrv_tmr_cmd_ticks(w_timer_command),
      .i_mrv_tmr_stat_busy(w_busy), .i_mrv_tmr_stat_expired(o_timer_expired),
      .o_mrv_irq_window_depth(o_irq_depth), .o_mrv_irq_window_prio(o_irq_floor)
  );

  m_vlsit_mrv_cpu_timer #(.PARA_TIMER_W(PARA_TIMER_W), .PARA_TIMER_DIV(PARA_TIMER_DIV)) u_timer (
      .i_clk(i_clk), .i_rst_n(i_rst_n), .i_command(w_timer_command),
      .i_count(w_ticks[PARA_TIMER_W-1:0]), .o_busy(w_busy), .o_expired(o_timer_expired)
  );
endmodule
