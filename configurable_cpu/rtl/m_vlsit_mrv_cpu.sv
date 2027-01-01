/*
 * Project      : MRV-CPU
 * Author       : MRV-CPU contributors (user)
 * AI Flow      : VLSIT RTL Generator
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-14
 * Description  : Configurable CPU, ROM routing, timer and APB4 requester.
 *                HDS v0.9, DEC-001/002/010/012/013/016. Three design sources.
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
    parameter logic [31:0] PARA_INT_VECTOR = 32'h0000_0100,
    // Parameter Description: Execution schedule.
    // Parameter values: 0 single-cycle or 1 multi-cycle.
    // Parameter unit: none.
    parameter logic [31:0] PARA_MULTI_CYCLE = 32'd0,
    // Parameter Description: Base stage count.
    // Parameter values: 2, 3, or 4 in multi-cycle.
    // Parameter unit: clock cycles.
    parameter logic [31:0] PARA_MULTI_CYCLES = 32'd4,
    // Parameter Description: Elaborated ROM path.
    // Parameter values: 0 direct or 1 BIU.
    // Parameter unit: none.
    parameter logic [31:0] PARA_FETCH_VIA_BIU = 32'd1,
    // Parameter Description: ROM read timing.
    // Parameter values: 0 combinational or 1 synchronous.
    // Parameter unit: none.
    parameter logic [31:0] PARA_ROM_SYNC = 32'd0,
    // Parameter Description: External interrupt inputs.
    // Parameter values: 1 through 8.
    // Parameter unit: sources.
    parameter logic [31:0] PARA_IRQ_NUM = 32'd4,
    // Parameter Description: Maximum interrupt nesting.
    // Parameter values: 1 through min(4, sources).
    // Parameter unit: handler frames.
    parameter logic [31:0] PARA_IRQ_NEST_DEPTH = 32'd2,
    // Parameter Description: Timer countdown width.
    // Parameter values: 1 through 32.
    // Parameter unit: bits.
    parameter logic [31:0] PARA_TIMER_W = 32'd20,
    // Parameter Description: Timer prescale period.
    // Parameter values: Positive, with 1 bypassing division.
    // Parameter unit: clock cycles.
    parameter logic [31:0] PARA_TIMER_DIV = 32'd800,
    // Parameter Description: Timer interrupt enable.
    // Parameter values: 0 or 1.
    // Parameter unit: none.
    parameter logic [31:0] PARA_TIMER_IRQ_EN = 32'd1,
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
    parameter logic [31:0] PARA_APB_PPROT = 32'd1,
    localparam logic [31:0] LPARA_OP_LUI = 32'd0,
    localparam logic [31:0] LPARA_OP_ADDI = 32'd1,
    localparam logic [31:0] LPARA_OP_LW = 32'd2,
    localparam logic [31:0] LPARA_OP_SW = 32'd3,
    localparam logic [31:0] LPARA_OP_BEQ = 32'd4,
    localparam logic [31:0] LPARA_OP_BNE = 32'd5,
    localparam logic [31:0] LPARA_OP_JAL = 32'd6,
    localparam logic [31:0] LPARA_OP_JALR = 32'd7,
    localparam logic [31:0] LPARA_OP_BSETI = 32'd8,
    localparam logic [31:0] LPARA_OP_BCLRI = 32'd9,
    localparam logic [31:0] LPARA_OP_BEXTI = 32'd10,
    localparam logic [31:0] LPARA_OP_CSRRW = 32'd11,
    localparam logic [31:0] LPARA_OP_CSRRS = 32'd12,
    localparam logic [31:0] LPARA_OP_CSRRC = 32'd13,
    localparam logic [31:0] LPARA_OP_MRET = 32'd14,
    localparam logic [31:0] LPARA_OP_WFI = 32'd15,
    localparam logic [31:0] LPARA_ROM_LIMIT = PARA_ROM_BASE + PARA_ROM_BYTES,
    localparam logic [31:0] LPARA_ROM_OVERFLOW = 32'(LPARA_ROM_LIMIT < PARA_ROM_BASE),
    localparam logic [31:0] LPARA_IRQ_SOURCES = PARA_IRQ_NUM + PARA_TIMER_IRQ_EN,
    localparam logic [31:0] LPARA_TIMER_DIV_W = (PARA_TIMER_DIV > 1) ? $clog2(PARA_TIMER_DIV) : 1,
    localparam logic [31:0] LPARA_MULTI_CYCLE_EN = 32'(PARA_MULTI_CYCLE == 32'd1),
    localparam logic [31:0] LPARA_ROM_SYNC_EN = 32'(PARA_ROM_SYNC == 32'd1),
    localparam logic [31:0] LPARA_TIMER_IRQ_ON = 32'(PARA_TIMER_IRQ_EN == 32'd1),
    localparam logic [31:0] LPARA_DEC_INSTRUCTION = 32'd0,
    localparam logic [31:0] LPARA_DEC_RS2 = 32'd32,
    localparam logic [31:0] LPARA_DEC_BRANCH = 32'd36,
    localparam logic [31:0] LPARA_DEC_BRANCH_TAKEN = 32'd37,
    localparam logic [31:0] LPARA_DEC_CSR_WRITE = 32'd38,
    localparam logic [31:0] LPARA_DEC_CSR_SEL = 32'd39,
    localparam logic [31:0] LPARA_DEC_RD = 32'd47,
    localparam logic [31:0] LPARA_DEC_IMM = 32'd51,
    localparam logic [31:0] LPARA_DEC_B = 32'd83,
    localparam logic [31:0] LPARA_DEC_A = 32'd115,
    localparam logic [31:0] LPARA_DEC_OP = 32'd147,
    localparam logic [31:0] LPARA_EX_LINK = 32'd0,
    localparam logic [31:0] LPARA_EX_REDIRECT = 32'd1,
    localparam logic [31:0] LPARA_EX_CAUSE = 32'd2,
    localparam logic [31:0] LPARA_EX_TRAP = 32'd6,
    localparam logic [31:0] LPARA_EX_CSR_WRITE = 32'd7,
    localparam logic [31:0] LPARA_EX_CSR_SEL = 32'd8,
    localparam logic [31:0] LPARA_EX_WRITE_RD = 32'd16,
    localparam logic [31:0] LPARA_EX_RD = 32'd17,
    localparam logic [31:0] LPARA_EX_WRITE_DATA = 32'd21,
    localparam logic [31:0] LPARA_EX_VALUE = 32'd53,
    localparam logic [31:0] LPARA_EX_OP = 32'd85,
    localparam logic [31:0] LPARA_MSTATUS = 32'h300,
    localparam logic [31:0] LPARA_MIE = 32'h304,
    localparam logic [31:0] LPARA_MTVEC = 32'h305,
    localparam logic [31:0] LPARA_MSCRATCH = 32'h340,
    localparam logic [31:0] LPARA_MEPC = 32'h341,
    localparam logic [31:0] LPARA_MCAUSE = 32'h342,
    localparam logic [31:0] LPARA_MTVAL = 32'h343,
    localparam logic [31:0] LPARA_MIP = 32'h344,
    localparam logic [31:0] LPARA_SEL_MSTATUS = 0,
    localparam logic [31:0] LPARA_SEL_MIE = 1,
    localparam logic [31:0] LPARA_SEL_MTVEC = 2,
    localparam logic [31:0] LPARA_SEL_MSCRATCH = 3,
    localparam logic [31:0] LPARA_SEL_MEPC = 4,
    localparam logic [31:0] LPARA_SEL_MCAUSE = 5,
    localparam logic [31:0] LPARA_SEL_MTVAL = 6,
    localparam logic [31:0] LPARA_SEL_MIP = 7,
    localparam logic [31:0] LPARA_INITIAL_MTVEC = {20'b0, PARA_INT_VECTOR[11:2], 2'b00},
    localparam logic [31:0] LPARA_GROUP_W = 2,
    localparam logic [31:0] LPARA_GROUPS = 32 / LPARA_GROUP_W,
    localparam logic [31:0] LPARA_CSR_VERSION = 32'h0001_0000,
    localparam logic [31:0] LPARA_CSR_ACCESS = 32'h0000_0002
) (
  // Clock and synchronous reset
  input  wire                     i_clk_core,
  input  wire                     i_rst_n_core,

  // External interrupt inputs
  input  wire  [PARA_IRQ_NUM-1:0] i_int_ext,

  // On-chip read-only memory
  output logic [31:0]             o_imem_addr,
  output logic                    o_imem_req,
  input  wire  [31:0]             i_imem_data,

  // APB4 requester
  output logic [31:0]             o_apb_paddr,
  output logic [31:0]             o_apb_pwdata,
  output logic [3:0]              o_apb_pstrb,
  output logic [2:0]              o_apb_pprot,
  output logic                    o_apb_pwrite,
  output logic                    o_apb_psel,
  output logic                    o_apb_penable,
  input  wire  [31:0]             i_apb_prdata,
  input  wire                     i_apb_pready,
  input  wire                     i_apb_pslverr,

  // Sticky APB fault status
  output logic                    o_sts_fault
);
  typedef enum logic [1:0] {
    ENUM_ST_FETCH = 2'd0,
    ENUM_ST_DECODE = 2'd1,
    ENUM_ST_EXECUTE = 2'd2,
    ENUM_ST_COMMIT = 2'd3
  } core_state_type_def;
  typedef enum logic [1:0] {
    ENUM_ST_IDLE = 2'd0,
    ENUM_ST_SETUP = 2'd1,
    ENUM_ST_ACCESS = 2'd2
  } apb_state_type_def;

  logic reg_fault;
  assign o_sts_fault = reg_fault;
  typedef logic [15:0] mrv_op_type_def;
  typedef logic [162:0] mrv_decode_type_def;
  typedef logic [88:0] mrv_execute_type_def;

  (* keep = "true" *) logic [LPARA_GROUPS-1:0] w_group_p, w_group_g, w_group_carry;
  (* keep = "true" *) logic [3:0] w_compare_equal;
  (* keep = "true" *) logic [6:0] w_pc_group_full;

  logic w_fetch_req, w_fetch_flush, w_inst_valid, w_inst_error;
  logic [31:0] w_fetch_addr, w_inst;
  logic w_mem_req, w_mem_write, reg_mem_done, reg_mem_error, reg_mem_apb_error;
  logic [31:0] w_mem_addr, w_mem_wdata, reg_mem_rdata, w_mem_response_addr;
  logic reg_timer_expired, w_timer_busy, w_timer_command;
  logic [3:0] w_irq_floor;
  logic [2:0] w_irq_depth;
  logic [31:0] w_ticks;

  // Elaboration severity tasks in an active generate block fail before simulation.
  if ((PARA_MULTI_CYCLE > 32'd1) || (PARA_FETCH_VIA_BIU > 32'd1) ||
      (PARA_ROM_SYNC > 32'd1) || (PARA_TIMER_IRQ_EN > 32'd1) ||
      ((!LPARA_MULTI_CYCLE_EN[0]) && LPARA_ROM_SYNC_EN[0]) ||
      (LPARA_MULTI_CYCLE_EN[0] && (PARA_MULTI_CYCLES < 2 || PARA_MULTI_CYCLES > 4))) begin : gen_bad_schedule
    // The diagnostic instance is deliberately undefined in an illegal build.
    m_mrv_cpu_invalid_schedule u_mrv_cpu_invalid_schedule ();
  end
  if ((PARA_IRQ_NUM < 1) || (PARA_IRQ_NUM > 8) ||
      (PARA_IRQ_NEST_DEPTH < 1) || (PARA_IRQ_NEST_DEPTH > 4) ||
      (PARA_IRQ_NEST_DEPTH > LPARA_IRQ_SOURCES) ||
      (PARA_TIMER_W < 1) || (PARA_TIMER_W > 32) || (PARA_TIMER_DIV < 1)) begin : gen_bad_peripheral
    m_mrv_cpu_invalid_irq_or_timer u_mrv_cpu_invalid_irq_or_timer ();
  end
  if ((PARA_ROM_BASE[1:0] != 2'b00) || (PARA_ROM_BYTES[1:0] != 2'b00) ||
      (PARA_ROM_BYTES == 0) || (PARA_LOCAL_BASE[3:0] != 4'b0) ||
      (PARA_RESET_VECTOR[1:0] != 2'b00) || (PARA_INT_VECTOR[1:0] != 2'b00) ||
      (PARA_RESET_VECTOR < PARA_ROM_BASE) ||
      ((PARA_RESET_VECTOR - PARA_ROM_BASE) >= PARA_ROM_BYTES) ||
      (PARA_INT_VECTOR[31:12] != 20'b0) ||
      (PARA_INT_VECTOR < PARA_ROM_BASE) ||
      ((PARA_INT_VECTOR - PARA_ROM_BASE) >= PARA_ROM_BYTES) ||
      (PARA_APB_PPROT > 32'd3)) begin : gen_bad_map
    m_mrv_cpu_invalid_address_map u_mrv_cpu_invalid_address_map ();
  end

  // Only one ROM route is elaborated. Route indices 0 and 1 are direct and BIU.
  for (genvar route_idx = 0; route_idx < 2; route_idx++) begin : gen_rom_route
    if (route_idx == PARA_FETCH_VIA_BIU) begin : gen_selected_route
      logic w_rom_lane_req, w_rom_lane_flush;
      logic [31:0] w_rom_lane_addr;
      if (route_idx == 1) begin : gen_biu_instruction_lane
        assign w_rom_lane_req = w_fetch_req;
        assign w_rom_lane_flush = w_fetch_flush;
        assign w_rom_lane_addr = w_fetch_addr;
      end else begin : gen_direct_instruction_lane
        assign w_rom_lane_req = w_fetch_req;
        assign w_rom_lane_flush = w_fetch_flush;
        assign w_rom_lane_addr = w_fetch_addr;
      end
      logic w_mapped, w_request;
      assign w_mapped = (w_rom_lane_addr >= PARA_ROM_BASE) &
                        ((w_rom_lane_addr < LPARA_ROM_LIMIT) | LPARA_ROM_OVERFLOW[0]) & (w_rom_lane_addr[1:0] == 2'b00);
      assign w_request = i_rst_n_core & w_rom_lane_req & ~w_rom_lane_flush;
      // Top-level ROM address is a byte address. The storage wrapper forms its index.
      assign o_imem_addr = w_rom_lane_addr;
      assign w_inst = i_imem_data;

      if (LPARA_ROM_SYNC_EN[0]) begin : gen_sync
        logic reg_pending;
        // A launched request has exactly one response slot at the next edge.
        // w_rom_lane_req holds the Core at FETCH. Cancellation drains the slot at that edge.
        assign o_imem_req = w_request & ~reg_pending & w_mapped;
        assign w_inst_error = w_request & ~reg_pending & ~w_mapped;
        assign w_inst_valid = w_request & (reg_pending | ~w_mapped);

        always_ff @(posedge i_clk_core) begin : p_ff_rom_pending
          if (!i_rst_n_core)
            reg_pending <= 1'b0;
          else
            reg_pending <= o_imem_req;
        end
      end else begin : gen_comb
        assign o_imem_req = w_request & w_mapped;
        assign w_inst_error = w_request & ~w_mapped;
        assign w_inst_valid = w_request;
      end
    end
  end

  // Scheduler, arithmetic and machine state.


  logic [31:0] reg_pc, reg_mtvec, reg_mscratch, reg_mepc, reg_mcause, reg_mtval;
  logic [LPARA_IRQ_SOURCES-1:0] reg_irq_enable;
  logic reg_mie, reg_mpie, reg_parked;
  (* async_reg = "true" *) logic [PARA_IRQ_NUM-1:0] reg_irq_meta, reg_irq_sync;
  logic [PARA_IRQ_NUM-1:0] reg_irq_history, reg_irq_pending;
  logic [LPARA_IRQ_SOURCES-1:0] w_irq_raw, w_irq_window, w_irq_eligible, w_irq_onehot;
  logic [4:0] w_irq_cause;
  logic [5:0] w_vector_low;
  logic [31:0] w_irq_vector;
  logic w_irq_take;

  logic [31:0] w_decode_word, w_imm, w_a, w_b, w_alu, w_csr_read, w_pc_plus_four;
  logic [1:0] w_i_address_low, w_s_address_low, w_address_base;
  logic [31:0] w_alu_a, w_store_data, w_sum;
  logic [31:0] w_decode_a, w_decode_b, w_execute_b;
  logic [3:0] w_read_address;
  logic w_equal, w_branch_taken, w_csr_legal, w_jump;
  mrv_op_type_def w_op;
  logic w_at_front, w_at_retire, w_fetch_accept, w_exec_valid;
  logic w_commit, w_finish, w_mem_access, w_fetch_trap, w_exec_trap, w_local_trap;
  logic reg_mem_active, w_mem_load;
  logic [3:0] w_mem_rd;
  mrv_op_type_def w_decode_op;
  mrv_decode_type_def w_decoded, w_dec;
  assign w_op = w_dec[LPARA_DEC_OP+:16];
  mrv_execute_type_def w_executed, w_ex;

  assign w_fetch_addr = reg_pc;
  // Increment the word PC in parallel groups rather than propagating
  // a carry through every upper bit between the PC and the link register.
  assign w_pc_plus_four[1:0] = reg_pc[1:0];
  for (genvar group = 0; group < 8; group++) begin : gen_pc_increment
    logic w_carry_in;
    if (group < 7) begin : gen_group_full
      assign w_pc_group_full[group] = &reg_pc[(2+group*4)+:4];
    end
    if (group == 0) begin : gen_first
      assign w_carry_in = 1'b1;
    end else begin : gen_upper
      assign w_carry_in = &w_pc_group_full[group-1:0];
    end
    if (group == 7) begin : gen_top_group
      assign w_pc_plus_four[31:30] = reg_pc[31:30] + 2'(w_carry_in);
    end else begin : gen_word_group
      assign w_pc_plus_four[(2+group*4)+:4] = reg_pc[(2+group*4)+:4] + 4'(w_carry_in);
    end
  end
  assign w_irq_take = i_rst_n_core & ~reg_fault & ~reg_parked & ~reg_mem_active &
                      w_at_front & reg_mie & (|w_irq_eligible);
  assign w_fetch_flush = w_irq_take;
  assign w_fetch_req = i_rst_n_core & ~reg_fault & ~reg_parked & ~reg_mem_active &
                      w_at_front & ~w_irq_take;
  assign w_fetch_accept = w_fetch_req & w_inst_valid;
  assign w_fetch_trap = w_fetch_accept & w_inst_error;

  if (LPARA_TIMER_IRQ_ON[0]) begin : gen_timer_irq
    assign w_irq_raw = {reg_timer_expired, reg_irq_pending};
  end else begin : gen_no_timer_irq
    assign w_irq_raw = reg_irq_pending;
  end

  for (genvar g_irq = 0; g_irq < LPARA_IRQ_SOURCES; g_irq++) begin : gen_priority
    logic reg_admitted;
    always_ff @(posedge i_clk_core) begin : p_ff_admission
      if (!i_rst_n_core)
        reg_admitted <= 1'b1;
      else
        reg_admitted <= (w_irq_depth < 3'(PARA_IRQ_NEST_DEPTH)) &
                        (4'(LPARA_IRQ_SOURCES - g_irq) > w_irq_floor);
    end
    // Local CSR writes update the window before their completion edge.
    // The memory interlock keeps fetch closed until after this mask is sampled.
    assign w_irq_window[g_irq] = w_irq_raw[g_irq] & reg_admitted;
    assign w_irq_eligible[g_irq] = w_irq_window[g_irq] & reg_irq_enable[g_irq];
    if (g_irq == 0) begin : gen_first
      assign w_irq_onehot[g_irq] = w_irq_eligible[g_irq];
    end else begin : gen_lower
      assign w_irq_onehot[g_irq] = w_irq_eligible[g_irq] & ~(|w_irq_eligible[g_irq-1:0]);
    end
  end

  assign w_irq_cause[4] = 1'b1;
  for (genvar bit_idx = 0; bit_idx < 4; bit_idx++) begin : gen_encode_irq
    logic [LPARA_IRQ_SOURCES-1:0] w_source_bit;
    for (genvar idx = 0; idx < LPARA_IRQ_SOURCES; idx++) begin : gen_source_bit
      assign w_source_bit[idx] = w_irq_onehot[idx] & (((idx >> bit_idx) & 1) != 0);
    end
    assign w_irq_cause[bit_idx] = |w_source_bit;
  end

  // The interrupt cause changes only the five low word-address bits directly.
  // Cache upper carry propagation when firmware writes mtvec so a late
  // interrupt priority decision does not feed a full-width incrementer.
  logic [5:0] w_source_vector [LPARA_IRQ_SOURCES];
  for (genvar irq = 0; irq < LPARA_IRQ_SOURCES; irq++) begin : gen_vector_offsets
    // Add each constant offset in parallel with priority selection.
    assign w_source_vector[irq] = ({1'b0, reg_mtvec[6:2]} + (6'd16 + 6'(irq))) &
                                  {6{w_irq_onehot[irq]}};
  end
  for (genvar bit_idx = 0; bit_idx < 6; bit_idx++) begin : gen_vector_select
    logic [LPARA_IRQ_SOURCES-1:0] w_bits;
    for (genvar irq = 0; irq < LPARA_IRQ_SOURCES; irq++) begin : gen_source
      assign w_bits[irq] = w_source_vector[irq][bit_idx];
    end
    assign w_vector_low[bit_idx] = |w_bits;
  end
  assign w_irq_vector[6:0] = {w_vector_low[4:0], 2'b00};
  for (genvar group = 0; group < 5; group++) begin : gen_vector_upper
    logic w_propagates;
    if (group == 0) begin : gen_first
      assign w_propagates = 1'b1;
    end else begin : gen_upper
      logic reg_propagates;
      assign w_propagates = reg_propagates;
      always_ff @(posedge i_clk_core) begin : p_ff_vector_carry
        if (!i_rst_n_core) begin
          reg_propagates <= &LPARA_INITIAL_MTVEC[(7 + group * 5)-1:7];
        end else if (w_exec_valid && w_ex[LPARA_EX_CSR_WRITE] &&
                     w_ex[LPARA_EX_CSR_SEL+LPARA_SEL_MTVEC]) begin
          reg_propagates <= &w_ex[LPARA_EX_WRITE_DATA+(7 + group * 5)-1:LPARA_EX_WRITE_DATA+7];
        end
      end
    end
    assign w_irq_vector[(7 + group * 5)+:5] =
        reg_mtvec[(7 + group * 5)+:5] + 5'(w_vector_low[5] & w_propagates);
  end

  always_ff @(posedge i_clk_core) begin : p_ff_irq_capture
    if (!i_rst_n_core) begin
      reg_irq_meta <= '0;
      reg_irq_sync <= '0;
      reg_irq_history <= '0;
      reg_irq_pending <= '0;
    end else begin
      reg_irq_meta <= i_int_ext;
      reg_irq_sync <= reg_irq_meta;
      reg_irq_history <= reg_irq_sync;
      reg_irq_pending <=
          (reg_irq_pending & ~(w_irq_onehot[PARA_IRQ_NUM-1:0] & {PARA_IRQ_NUM{w_irq_take}})) |
          (reg_irq_sync & ~reg_irq_history);
    end
  end

  // Detect each supported encoding directly and validate only the registers it uses.
  logic w_rd_ok, w_rs1_ok, w_rs2_ok;
  assign w_rd_ok = ~w_decode_word[11];
  assign w_rs1_ok = ~w_decode_word[19];
  assign w_rs2_ok = ~w_decode_word[24];

  assign w_decode_op[LPARA_OP_LUI] = (w_decode_word[6:0] == 7'b0110111) &
      w_rd_ok;
  assign w_decode_op[LPARA_OP_ADDI] = (w_decode_word[6:0] == 7'b0010011) &
      (w_decode_word[14:12] == 3'b000) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_LW] = (w_decode_word[6:0] == 7'b0000011) &
      (w_decode_word[14:12] == 3'b010) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_SW] = (w_decode_word[6:0] == 7'b0100011) &
      (w_decode_word[14:12] == 3'b010) &
      w_rs1_ok &
      w_rs2_ok;
  assign w_decode_op[LPARA_OP_BEQ] = (w_decode_word[6:0] == 7'b1100011) &
      (w_decode_word[14:12] == 3'b000) &
      w_rs1_ok &
      w_rs2_ok;
  assign w_decode_op[LPARA_OP_BNE] = (w_decode_word[6:0] == 7'b1100011) &
      (w_decode_word[14:12] == 3'b001) &
      w_rs1_ok &
      w_rs2_ok;
  assign w_decode_op[LPARA_OP_JAL] = (w_decode_word[6:0] == 7'b1101111) &
      w_rd_ok;
  assign w_decode_op[LPARA_OP_JALR] = (w_decode_word[6:0] == 7'b1100111) &
      (w_decode_word[14:12] == 3'b000) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_BSETI] = (w_decode_word[6:0] == 7'b0010011) &
      (w_decode_word[14:12] == 3'b001) &
      (w_decode_word[31:25] == 7'b0010100) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_BCLRI] = (w_decode_word[6:0] == 7'b0010011) &
      (w_decode_word[14:12] == 3'b001) &
      (w_decode_word[31:25] == 7'b0100100) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_BEXTI] = (w_decode_word[6:0] == 7'b0010011) &
      (w_decode_word[14:12] == 3'b101) &
      (w_decode_word[31:25] == 7'b0100100) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_CSRRW] = (w_decode_word[6:0] == 7'b1110011) &
      (w_decode_word[14:12] == 3'b001) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_CSRRS] = (w_decode_word[6:0] == 7'b1110011) &
      (w_decode_word[14:12] == 3'b010) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_CSRRC] = (w_decode_word[6:0] == 7'b1110011) &
      (w_decode_word[14:12] == 3'b011) &
      w_rd_ok &
      w_rs1_ok;
  assign w_decode_op[LPARA_OP_MRET] = (w_decode_word == 32'h3020_0073);
  assign w_decode_op[LPARA_OP_WFI] = (w_decode_word == 32'h1050_0073);

  // Immediate fields share their sign extension. Distinguish branch,
  // store and jump formats using only the bits that distinguish legal opcodes.
  logic w_s_imm, w_b_imm, w_j_imm, w_split_imm;
  assign w_s_imm = ~w_decode_word[6] & w_decode_word[5] & ~w_decode_word[4];
  assign w_b_imm = w_decode_word[6] & w_decode_word[5] & ~w_decode_word[4] & ~w_decode_word[2];
  assign w_j_imm = w_decode_word[6] & w_decode_word[3];
  assign w_split_imm = w_s_imm | w_b_imm;
  assign w_imm[31:20] = {12{w_decode_word[31]}};
  assign w_imm[19:12] = w_j_imm ? w_decode_word[19:12] : {8{w_decode_word[31]}};
  assign w_imm[11] = w_j_imm ? w_decode_word[20] :
                     ((w_b_imm & w_decode_word[7]) | (~w_b_imm & w_decode_word[31]));
  assign w_imm[10:5] = w_decode_word[30:25];
  assign w_imm[4:1] = w_split_imm ? w_decode_word[11:8] : w_decode_word[24:21];
  assign w_imm[0] = ~(w_b_imm | w_j_imm) & (w_s_imm ? w_decode_word[7] : w_decode_word[20]);

  logic [3:0] w_rf_rd;
  logic w_rf_write;
  logic [31:0] w_rf_data;
  assign w_rf_rd = reg_mem_active ? w_mem_rd : w_ex[LPARA_EX_RD+:4];
  assign w_rf_write = (w_exec_valid & w_ex[LPARA_EX_WRITE_RD]) |
                       (i_rst_n_core & reg_mem_active & reg_mem_done & ~reg_mem_error &
                        ~reg_mem_apb_error & w_mem_load);
  assign w_rf_data = reg_mem_active ? reg_mem_rdata : (w_ex[LPARA_EX_LINK] ? w_pc_plus_four : w_ex[LPARA_EX_VALUE+:32]);
  if (1'b1) begin : gen_regfile
    logic [31:0] reg_words [15:1];
    logic [31:0] w_words [15:0];

    assign w_words[0] = '0;

    assign w_a = w_words[w_read_address];
    if (!LPARA_MULTI_CYCLE_EN[0]) begin : gen_dual_read
      assign w_b = w_words[w_decode_word[23:20]];
    end else begin : gen_single_read
      assign w_b = '0;
    end

    for (genvar index = 1; index < 16; index++) begin : gen_word
      logic w_write;
      assign w_words[index] = reg_words[index];
      assign w_write = w_rf_write & (w_rf_rd == 4'(index));
      always_ff @(posedge i_clk_core) begin : p_ff_word
        if (!i_rst_n_core) begin
          reg_words[index] <= '0;
        end else if (w_write) begin
          reg_words[index] <= w_rf_data;
        end
      end
    end
  end
  if (1'b1) begin : gen_alu
    logic [31:0] w_mask;

    // Two-bit slices compute both sums in parallel with the carry lookahead.
    for (genvar group = 0; group < LPARA_GROUPS; group++) begin : gen_group
      logic [LPARA_GROUP_W:0] w_no_carry;
      logic [LPARA_GROUP_W-1:0] w_with_carry;
      assign w_no_carry = {1'b0, w_alu_a[(LPARA_GROUP_W * group)+:LPARA_GROUP_W]} +
                          {1'b0, w_dec[LPARA_DEC_IMM+(LPARA_GROUP_W * group)+:LPARA_GROUP_W]};
      assign w_with_carry = w_no_carry[LPARA_GROUP_W-1:0] + 1'b1;
      assign w_group_p[group] = &(w_alu_a[(LPARA_GROUP_W * group)+:LPARA_GROUP_W] ^ w_dec[LPARA_DEC_IMM+(LPARA_GROUP_W * group)+:LPARA_GROUP_W]);
      assign w_group_g[group] = w_no_carry[LPARA_GROUP_W];

      if (group == 0) begin : gen_first
        assign w_group_carry[group] = 1'b0;
      end else begin : gen_upper
        logic [group-1:0] w_term;
        assign w_term[group-1] = w_group_g[group-1];
        for (genvar lower = 0; lower < group-1; lower++) begin : gen_carry
          assign w_term[lower] = w_group_g[lower] & (&w_group_p[group-1:lower+1]);
        end
        assign w_group_carry[group] = |w_term;
      end

      assign w_sum[(LPARA_GROUP_W * group)+:LPARA_GROUP_W] = w_group_carry[group] ? w_with_carry : w_no_carry[LPARA_GROUP_W-1:0];
    end


    assign w_mask = 32'b1 << w_dec[LPARA_DEC_IMM+4:LPARA_DEC_IMM+0];

    logic w_arithmetic;
    assign w_arithmetic = w_op[LPARA_OP_ADDI] | w_op[LPARA_OP_LW] | w_op[LPARA_OP_SW] |
                          w_op[LPARA_OP_BEQ] | w_op[LPARA_OP_BNE] | w_op[LPARA_OP_JAL] |
                          w_op[LPARA_OP_JALR];
    assign w_alu = ({32{w_arithmetic}} & w_sum) |
        ({32{w_op[LPARA_OP_LUI]}} & {w_dec[LPARA_DEC_INSTRUCTION+12+:20], 12'b0}) |
        ({32{w_op[LPARA_OP_BSETI] | w_op[LPARA_OP_BCLRI]}} &
         ((w_alu_a & ~w_mask) | (w_mask & {32{w_op[LPARA_OP_BSETI]}}))) |
        {31'b0, w_op[LPARA_OP_BEXTI] & (|(w_alu_a & w_mask))};
  end
  logic [31:0] w_compare_a, w_compare_b;
  assign w_compare_a = LPARA_MULTI_CYCLE_EN[0] ? w_dec[LPARA_DEC_A+:32] : w_a;
  assign w_compare_b = w_execute_b;
  for (genvar group = 0; group < 4; group++) begin : gen_branch_compare
    assign w_compare_equal[group] = (w_compare_a[group*8+:8] == w_compare_b[group*8+:8]);
  end
  assign w_equal = &w_compare_equal;

  always_comb begin : p_com_operands
    w_decoded[LPARA_DEC_OP+:16] = w_decode_op;
    w_decoded[LPARA_DEC_BRANCH] = w_decode_op[LPARA_OP_BEQ] | w_decode_op[LPARA_OP_BNE];
    w_decoded[LPARA_DEC_A+:32] = (w_j_imm || (!LPARA_MULTI_CYCLE_EN[0] && w_b_imm)) ?
                  reg_pc : w_decode_a;
    w_decoded[LPARA_DEC_B+:32] = w_decode_b;
    w_decoded[LPARA_DEC_IMM+:32] = w_imm;
    w_decoded[LPARA_DEC_RD+:4] = w_decode_word[10:7];
    w_decoded[LPARA_DEC_CSR_SEL+LPARA_SEL_MSTATUS] = (w_decode_word[31:20] == LPARA_MSTATUS[11:0]);
    w_decoded[LPARA_DEC_CSR_SEL+LPARA_SEL_MIE] = (w_decode_word[31:20] == LPARA_MIE[11:0]);
    w_decoded[LPARA_DEC_CSR_SEL+LPARA_SEL_MTVEC] = (w_decode_word[31:20] == LPARA_MTVEC[11:0]);
    w_decoded[LPARA_DEC_CSR_SEL+LPARA_SEL_MSCRATCH] = (w_decode_word[31:20] == LPARA_MSCRATCH[11:0]);
    w_decoded[LPARA_DEC_CSR_SEL+LPARA_SEL_MEPC] = (w_decode_word[31:20] == LPARA_MEPC[11:0]);
    w_decoded[LPARA_DEC_CSR_SEL+LPARA_SEL_MCAUSE] = (w_decode_word[31:20] == LPARA_MCAUSE[11:0]);
    w_decoded[LPARA_DEC_CSR_SEL+LPARA_SEL_MTVAL] = (w_decode_word[31:20] == LPARA_MTVAL[11:0]);
    w_decoded[LPARA_DEC_CSR_SEL+LPARA_SEL_MIP] = (w_decode_word[31:20] == LPARA_MIP[11:0]);
    w_decoded[LPARA_DEC_CSR_WRITE] = w_decode_op[LPARA_OP_CSRRW] | (w_decode_word[19:15] != 5'd0);
    w_decoded[LPARA_DEC_BRANCH_TAKEN] = (w_decode_op[LPARA_OP_BEQ] & w_equal) |
                             (w_decode_op[LPARA_OP_BNE] & ~w_equal);
    w_decoded[LPARA_DEC_RS2+:4] = w_decode_word[23:20];
    w_decoded[LPARA_DEC_INSTRUCTION+:32] = w_decode_word;
  end

  // The Core allocates one fetch slot. No branch has a speculative successor.
  // Only admission of an interrupt can cancel the current ROM response.
  if (LPARA_MULTI_CYCLE_EN[0]) begin : gen_multi
    core_state_type_def reg_fsm_core_current_state;
    mrv_decode_type_def reg_dec;
    assign w_at_front = (reg_fsm_core_current_state == ENUM_ST_FETCH);
    // Each multi-cycle schedule shares one read port across two states.
    assign w_alu_a = w_dec[LPARA_DEC_BRANCH] ? reg_pc : w_dec[LPARA_DEC_A+:32];
    assign w_store_data = w_execute_b;
    assign w_branch_taken = w_dec[LPARA_DEC_BRANCH] & (w_equal ^ w_dec[LPARA_DEC_OP+LPARA_OP_BNE]);
    // Execute/commit stays selected until the BIU responds.
    assign w_mem_load = w_ex[LPARA_EX_OP];
    assign w_mem_rd = w_ex[LPARA_EX_RD+:4];

    if (PARA_MULTI_CYCLES == 2) begin : gen_fetch_decode
      assign w_decode_word = w_inst;
      assign w_read_address = (reg_fsm_core_current_state == ENUM_ST_EXECUTE) ?
                              w_dec[LPARA_DEC_RS2+:4] : w_decode_word[18:15];
      assign w_decode_a = w_a;
      assign w_decode_b = '0;
      assign w_execute_b = w_a;
      always_ff @(posedge i_clk_core) begin : p_ff_fetch_decode
        if (i_rst_n_core && w_fetch_accept && !w_inst_error)
          reg_dec <= w_decoded;
      end
    end else begin : gen_split_decode
      logic [31:0] reg_instruction, reg_first_operand;
      assign w_decode_word = reg_instruction;
      assign w_read_address = w_at_front ? w_inst[18:15] : reg_instruction[23:20];
      assign w_decode_a = reg_first_operand;
      assign w_decode_b = w_a;
      assign w_execute_b = w_dec[LPARA_DEC_B+:32];
      always_ff @(posedge i_clk_core) begin : p_ff_fetch_instruction
        if (i_rst_n_core && w_fetch_accept && !w_inst_error) begin
          reg_instruction <= w_inst;
          reg_first_operand <= w_a;
        end
        if (i_rst_n_core && (reg_fsm_core_current_state == ENUM_ST_DECODE))
          reg_dec <= w_decoded;
      end
    end
    assign w_dec = reg_dec;

    if (PARA_MULTI_CYCLES == 4) begin : gen_split_commit
      mrv_execute_type_def reg_ex;
      assign w_at_retire = (reg_fsm_core_current_state == ENUM_ST_COMMIT);
      logic [3:0] reg_branch_equal;
      logic reg_branch_eq, reg_branch_ne, reg_branch_unaligned;
      logic w_branch_match;
      assign w_branch_match = (reg_branch_eq & (&reg_branch_equal)) |
                              (reg_branch_ne & ~(&reg_branch_equal));
      always_comb begin : p_com_commit_payload
        w_ex = reg_ex;
        w_ex[LPARA_EX_REDIRECT] = reg_ex[LPARA_EX_REDIRECT] | w_branch_match;
        w_ex[LPARA_EX_TRAP] = reg_ex[LPARA_EX_TRAP] | (w_branch_match & reg_branch_unaligned);
      end
      always_ff @(posedge i_clk_core) begin : p_ff_execute_payload
        if (i_rst_n_core && (reg_fsm_core_current_state == ENUM_ST_EXECUTE)) begin
          reg_ex <= w_executed;
          reg_branch_equal <= w_compare_equal;
          reg_branch_eq <= w_dec[LPARA_DEC_OP+LPARA_OP_BEQ];
          reg_branch_ne <= w_dec[LPARA_DEC_OP+LPARA_OP_BNE];
          reg_branch_unaligned <= w_dec[LPARA_DEC_INSTRUCTION+8];
        end
      end
    end else begin : gen_combined_commit
      assign w_at_retire = (reg_fsm_core_current_state == ENUM_ST_EXECUTE);
      assign w_ex = w_executed;
    end

    core_state_type_def w_fsm_core_nxt_state;
    always_comb begin : p_com_core_state
      w_fsm_core_nxt_state = reg_fsm_core_current_state;
      case (reg_fsm_core_current_state)
        ENUM_ST_FETCH: if (w_fetch_accept && !w_inst_error)
          w_fsm_core_nxt_state = (PARA_MULTI_CYCLES == 2) ? ENUM_ST_EXECUTE : ENUM_ST_DECODE;
        ENUM_ST_DECODE: w_fsm_core_nxt_state = ENUM_ST_EXECUTE;
        ENUM_ST_EXECUTE: begin
          if (PARA_MULTI_CYCLES == 4)
            w_fsm_core_nxt_state = ENUM_ST_COMMIT;
          else if (w_finish)
            w_fsm_core_nxt_state = ENUM_ST_FETCH;
        end
        ENUM_ST_COMMIT:
          if (w_finish)
            w_fsm_core_nxt_state = ENUM_ST_FETCH;
        default: w_fsm_core_nxt_state = ENUM_ST_FETCH;
      endcase
    end

    always_ff @(posedge i_clk_core) begin : p_ff_core_state
      if (!i_rst_n_core)
        reg_fsm_core_current_state <= ENUM_ST_FETCH;
      else
        reg_fsm_core_current_state <= w_fsm_core_nxt_state;
    end
  end else begin : gen_single
    logic reg_mem_load;
    logic [3:0] reg_mem_rd;
    assign w_at_front = 1'b1;
    assign w_at_retire = w_fetch_accept & ~w_inst_error;
    assign w_decode_word = w_inst;
    assign w_decode_a = w_a;
    assign w_decode_b = w_b;
    assign w_execute_b = w_b;
    assign w_dec = w_decoded;
    assign w_ex = w_executed;
    assign w_read_address = w_decode_word[18:15];
    assign w_alu_a = w_dec[LPARA_DEC_A+:32];
    assign w_store_data = w_dec[LPARA_DEC_B+:32];
    assign w_branch_taken = w_dec[LPARA_DEC_BRANCH_TAKEN];
    assign w_mem_load = reg_mem_load;
    assign w_mem_rd = reg_mem_rd;

    always_ff @(posedge i_clk_core) begin : p_ff_single_mem_tag
      if (w_mem_req) begin
        reg_mem_load <= ~w_mem_write;
        reg_mem_rd <= w_ex[LPARA_EX_RD+:4];
      end
    end
  end

  assign w_csr_legal = |w_dec[LPARA_DEC_CSR_SEL+:8];
  assign w_csr_read =
      ({32{w_dec[LPARA_DEC_CSR_SEL+LPARA_SEL_MSTATUS]}} & {19'b0, 2'b11, 3'b0, reg_mpie, 3'b0, reg_mie, 3'b0}) |
      ({32{w_dec[LPARA_DEC_CSR_SEL+LPARA_SEL_MIE]}} & (32'(reg_irq_enable) << 16)) |
      ({32{w_dec[LPARA_DEC_CSR_SEL+LPARA_SEL_MTVEC]}} & reg_mtvec) |
      ({32{w_dec[LPARA_DEC_CSR_SEL+LPARA_SEL_MSCRATCH]}} & reg_mscratch) |
      ({32{w_dec[LPARA_DEC_CSR_SEL+LPARA_SEL_MEPC]}} & reg_mepc) |
      ({32{w_dec[LPARA_DEC_CSR_SEL+LPARA_SEL_MCAUSE]}} & reg_mcause) |
      ({32{w_dec[LPARA_DEC_CSR_SEL+LPARA_SEL_MTVAL]}} & reg_mtval) |
      ({32{w_dec[LPARA_DEC_CSR_SEL+LPARA_SEL_MIP]}} & (32'(w_irq_window) << 16));

  assign w_jump = w_dec[LPARA_DEC_OP+LPARA_OP_JAL] | w_dec[LPARA_DEC_OP+LPARA_OP_JALR];

  logic w_csr_op, w_bad_instruction, w_bad_control, w_bad_data, w_control, w_data;
  logic [31:0] w_value, w_csr_operand, w_csr_write_data, w_redirect_address;
  assign w_csr_op = w_op[LPARA_OP_CSRRW] | w_op[LPARA_OP_CSRRS] | w_op[LPARA_OP_CSRRC];
  assign w_control = w_jump | (w_branch_taken & ~(LPARA_MULTI_CYCLE_EN[0] & (PARA_MULTI_CYCLES == 32'd4)));
  assign w_data = w_op[LPARA_OP_LW] | w_op[LPARA_OP_SW];
  assign w_bad_instruction = (~(|w_op)) | (w_csr_op & ~w_csr_legal);
  // The word-aligned PC makes PC-relative alignment a test of one immediate bit.
  // Load, store and JALR use their raw immediate bits and only two operand bits.
  assign w_address_base = LPARA_MULTI_CYCLE_EN[0] ? w_dec[LPARA_DEC_A+:2] : w_a[1:0];
  assign w_i_address_low = w_address_base + w_dec[LPARA_DEC_INSTRUCTION+20+:2];
  assign w_s_address_low = w_address_base + w_dec[LPARA_DEC_INSTRUCTION+7+:2];
  assign w_bad_control =
      (w_branch_taken & w_dec[LPARA_DEC_INSTRUCTION+8] & ~(LPARA_MULTI_CYCLE_EN[0] & (PARA_MULTI_CYCLES == 32'd4))) |
      (w_op[LPARA_OP_JAL] & w_dec[LPARA_DEC_INSTRUCTION+21]) |
      (w_op[LPARA_OP_JALR] & w_i_address_low[1]);
  assign w_bad_data =
      (w_op[LPARA_OP_LW] & (|w_i_address_low)) |
      (w_op[LPARA_OP_SW] & (|w_s_address_low));
  assign w_value =
      {w_alu[31:1], w_alu[0] & ~w_op[LPARA_OP_JALR]} |
      ({32{w_csr_op & w_csr_legal}} & w_csr_read) |
      ({32{w_bad_instruction}} & w_dec[LPARA_DEC_INSTRUCTION+:32]) |
      ({32{w_op[LPARA_OP_MRET]}} & reg_mepc);
  if (LPARA_MULTI_CYCLE_EN[0] && PARA_MULTI_CYCLES == 4) begin : gen_pc_registered_target
    assign w_redirect_address = w_ex[LPARA_EX_VALUE+:32];
  end else begin : gen_pc_live_target
    assign w_redirect_address = w_op[LPARA_OP_MRET] ? reg_mepc : w_sum;
  end
  assign w_csr_operand = w_dec[LPARA_DEC_A+:32];
  assign w_csr_write_data = (w_csr_read & ~({32{w_op[LPARA_OP_CSRRC]}} & w_csr_operand) &
                              {32{~w_op[LPARA_OP_CSRRW]}}) |
                             (w_csr_operand & {32{~w_op[LPARA_OP_CSRRC]}});

  always_comb begin : p_com_execute
    w_executed = '0;
    w_executed[LPARA_EX_OP+:4] = {w_op[LPARA_OP_WFI], w_op[LPARA_OP_MRET], w_op[LPARA_OP_SW], w_op[LPARA_OP_LW]};
    w_executed[LPARA_EX_VALUE+:32] = w_value;
    if (LPARA_MULTI_CYCLE_EN[0] && (PARA_MULTI_CYCLES == 4))
      w_executed[LPARA_EX_WRITE_DATA+:32] =
          ({32{w_op[LPARA_OP_SW]}} & w_store_data) | ({32{w_csr_op}} & w_csr_write_data);
    else
      w_executed[LPARA_EX_WRITE_DATA+:32] = w_csr_write_data;
    w_executed[LPARA_EX_RD+:4] = w_dec[LPARA_DEC_RD+:4];
    w_executed[LPARA_EX_CSR_SEL+:8] = w_dec[LPARA_DEC_CSR_SEL+:8];
    w_executed[LPARA_EX_REDIRECT] = w_control | w_op[LPARA_OP_MRET];
    w_executed[LPARA_EX_CAUSE+:4] = {1'b0, w_data, w_bad_instruction | w_op[LPARA_OP_SW], 1'b0};
    w_executed[LPARA_EX_TRAP] = w_bad_instruction | w_bad_control | w_bad_data;
    w_executed[LPARA_EX_LINK] = w_jump;
    w_executed[LPARA_EX_CSR_WRITE] = w_csr_op & w_csr_legal & w_dec[LPARA_DEC_CSR_WRITE];
    w_executed[LPARA_EX_WRITE_RD] = (w_op[LPARA_OP_JAL] & ~w_dec[LPARA_DEC_INSTRUCTION+21]) |
                   (w_op[LPARA_OP_JALR] & ~w_i_address_low[1]) | (w_csr_op & w_csr_legal) | w_op[LPARA_OP_LUI] | w_op[LPARA_OP_ADDI] |
                   w_op[LPARA_OP_BSETI] | w_op[LPARA_OP_BCLRI] | w_op[LPARA_OP_BEXTI];
  end

  assign w_mem_access = w_ex[LPARA_EX_OP] | w_ex[LPARA_EX_OP+1];
  assign w_exec_valid = i_rst_n_core & w_at_retire & ~reg_mem_active & ~reg_fault;
  assign w_exec_trap = w_exec_valid & w_ex[LPARA_EX_TRAP];
  assign w_local_trap = i_rst_n_core & reg_mem_active & reg_mem_done & reg_mem_error;
  assign w_mem_req = w_exec_valid & w_mem_access & ~w_ex[LPARA_EX_TRAP];
  assign w_mem_write = w_ex[LPARA_EX_OP+1];
  if (LPARA_MULTI_CYCLE_EN[0] && PARA_MULTI_CYCLES == 4) begin : gen_mem_registered
    assign w_mem_addr = w_ex[LPARA_EX_VALUE+:32];
    assign w_mem_wdata = w_ex[LPARA_EX_WRITE_DATA+:32];
  end else begin : gen_mem_execute
    // Address and data are sampled only for an evaluated load or store.
    assign w_mem_addr = w_sum;
    assign w_mem_wdata = w_store_data;
  end
  assign w_commit = i_rst_n_core & ~reg_fault &
                    ((w_exec_valid & ~w_ex[LPARA_EX_TRAP] & ~w_mem_access) |
                     (reg_mem_active & reg_mem_done & ~reg_mem_error & ~reg_mem_apb_error));
  assign w_finish = w_commit | w_exec_trap | (reg_mem_active & reg_mem_done);

  logic w_trap_entry, w_fault_entry, w_vector_irq, w_redirect_commit, w_sequential_commit;
  logic w_machine_csr_commit;
  logic [7:0] w_csr_we;
  logic [31:0] w_csr_wdata, w_next_pc, w_trap_cause, w_trap_value;

  assign w_trap_entry = w_irq_take | w_fetch_trap | w_exec_trap | w_local_trap;
  assign w_fault_entry = reg_mem_active & reg_mem_done & reg_mem_apb_error;
  assign w_vector_irq = w_irq_take & reg_mtvec[0];
  assign w_redirect_commit = w_exec_valid & w_ex[LPARA_EX_REDIRECT] & ~w_ex[LPARA_EX_TRAP];
  assign w_sequential_commit = (w_commit & reg_mem_active) |
                        (w_exec_valid & ~w_ex[LPARA_EX_REDIRECT] & ~w_ex[LPARA_EX_TRAP] & ~w_mem_access);
  assign w_machine_csr_commit = w_exec_valid & w_ex[LPARA_EX_CSR_WRITE];
  assign w_csr_we = w_ex[LPARA_EX_CSR_SEL+:8] & {8{w_machine_csr_commit}};
  assign w_csr_wdata = w_ex[LPARA_EX_WRITE_DATA+:32];
  assign w_next_pc =
      ({32{w_trap_entry & ~w_vector_irq}} & {reg_mtvec[31:2], 2'b00}) |
      ({32{w_vector_irq}} & w_irq_vector) |
      ({32{w_redirect_commit}} & {w_redirect_address[31:2], 2'b00}) |
      ({32{w_sequential_commit}} & {w_pc_plus_four[31:2], 2'b00});
  assign w_trap_cause =
      ({32{w_irq_take}} & {1'b1, 26'b0, w_irq_cause}) |
      {31'b0, w_fetch_trap & (reg_pc[1:0] == 2'b00)} |
      ({32{w_local_trap}} & {29'b0, 1'b1, ~w_mem_load, 1'b1}) |
      ({32{w_exec_trap}} & {28'b0, w_ex[LPARA_EX_CAUSE+:4]});
  assign w_trap_value =
      ({32{w_fetch_trap}} & reg_pc) |
      ({32{w_exec_trap}} & w_ex[LPARA_EX_VALUE+:32]) |
      ({32{w_local_trap}} & w_mem_response_addr);

  always_ff @(posedge i_clk_core) begin : p_ff_architectural_state
    if (!i_rst_n_core) begin
      reg_pc <= PARA_RESET_VECTOR;
      reg_mtvec <= LPARA_INITIAL_MTVEC;
      reg_mie <= 1'b0;
      reg_mpie <= 1'b0;
      reg_irq_enable <= '0;
      reg_mepc <= '0;
      reg_mcause <= '0;
      reg_mtval <= '0;
      reg_mscratch <= '0;
      reg_parked <= 1'b0;
      reg_mem_active <= 1'b0;
      reg_fault <= 1'b0;
    end else begin
      if (w_mem_req)
        reg_mem_active <= 1'b1;
      else if (reg_mem_done)
        reg_mem_active <= 1'b0;

      if (w_commit & ~reg_mem_active & w_ex[LPARA_EX_OP+3])
        reg_parked <= 1'b1;
      else if (|(w_irq_raw & reg_irq_enable))
        reg_parked <= 1'b0;

      if (w_fault_entry)
        reg_fault <= 1'b1;

      if (w_trap_entry | w_commit)
        reg_pc <= w_next_pc;

      case (1'b1)
        w_trap_entry: begin
          reg_mie <= 1'b0;
          reg_mpie <= reg_mie;
        end
        (w_commit & ~reg_mem_active & w_ex[LPARA_EX_OP+2]): begin
          reg_mie <= reg_mpie;
          reg_mpie <= 1'b1;
        end
        w_csr_we[LPARA_SEL_MSTATUS]: begin
          reg_mie <= w_csr_wdata[3];
          reg_mpie <= w_csr_wdata[7];
        end
        default: ;
      endcase

      if (w_csr_we[LPARA_SEL_MTVEC])
        reg_mtvec <= {w_csr_wdata[31:2], (w_csr_wdata[1:0] == 2'b01) ? 2'b01 : 2'b00};
      if (w_csr_we[LPARA_SEL_MIE])
        reg_irq_enable <= w_csr_wdata[16+:LPARA_IRQ_SOURCES];
      if (w_csr_we[LPARA_SEL_MSCRATCH])
        reg_mscratch <= w_csr_wdata;
      if (w_trap_entry | w_csr_we[LPARA_SEL_MEPC])
        reg_mepc <= (reg_pc & {32{w_trap_entry}}) |
                    ({w_csr_wdata[31:2], 2'b00} & {32{w_csr_we[LPARA_SEL_MEPC]}});
      if (w_trap_entry | w_csr_we[LPARA_SEL_MCAUSE])
        reg_mcause <= w_trap_cause | (w_csr_wdata & {32{w_csr_we[LPARA_SEL_MCAUSE]}});
      if (w_trap_entry | w_csr_we[LPARA_SEL_MTVAL])
        reg_mtval <= w_trap_value | (w_csr_wdata & {32{w_csr_we[LPARA_SEL_MTVAL]}});
    end
  end

  // APB4 command, response and generated local CSR block.
  apb_state_type_def reg_fsm_apb_current_state, w_fsm_apb_nxt_state;

  logic reg_csr_rst_n;
  logic [31:0] reg_addr, reg_wdata;
  logic reg_write;
  logic w_local, w_local_invalid, w_local_select, w_local_ready, w_local_error;
  logic [31:0] w_local_data;
  logic [31:0] w_version;
  logic [1:0] w_csr_access;
  logic w_complete;

  assign w_local = (reg_addr[31:4] == PARA_LOCAL_BASE[31:4]);
  always_comb begin : p_com_local_guard
    w_local_invalid = 1'b1;
    case (reg_addr[3:0])
      4'h0, 4'h8: w_local_invalid = reg_write;
      4'h4: w_local_invalid = ~reg_write;
      4'hc: w_local_invalid = reg_write &
                             ((reg_wdata[3:0] > 4'(LPARA_IRQ_SOURCES)) |
                              (reg_wdata[6:4] > 3'(PARA_IRQ_NEST_DEPTH)));
      default: ;
    endcase
  end

  assign o_apb_psel = (reg_fsm_apb_current_state != ENUM_ST_IDLE) & ~w_local;
  assign o_apb_penable = (reg_fsm_apb_current_state == ENUM_ST_ACCESS) & ~w_local;
  assign o_apb_paddr = reg_addr;
  // The descriptor remains held through response consumption.
  assign w_mem_response_addr = reg_addr;
  assign o_apb_pwdata = reg_wdata;
  assign o_apb_pwrite = reg_write;
  assign o_apb_pstrb = (o_apb_psel && reg_write) ? 4'hf : 4'h0;
  assign o_apb_pprot = PARA_APB_PPROT[2:0];

  assign w_local_select = i_rst_n_core & w_local & ~w_local_invalid &
                          (reg_fsm_apb_current_state != ENUM_ST_IDLE);
  assign w_complete = (reg_fsm_apb_current_state == ENUM_ST_ACCESS) &
                      (w_local ? (w_local_invalid | w_local_ready) : i_apb_pready);
  assign w_timer_command = i_rst_n_core & w_local_select & w_complete &
                           ~w_local_error & reg_write & (reg_addr[3:0] == 4'h4);

  always_comb begin : p_com_apb_state
    w_fsm_apb_nxt_state = reg_fsm_apb_current_state;
    case (reg_fsm_apb_current_state)
      ENUM_ST_IDLE:
        if (w_mem_req && !reg_mem_done)
          w_fsm_apb_nxt_state = ENUM_ST_SETUP;
      ENUM_ST_SETUP: w_fsm_apb_nxt_state = ENUM_ST_ACCESS;
      ENUM_ST_ACCESS:
        if (w_complete)
          w_fsm_apb_nxt_state = ENUM_ST_IDLE;
      default: w_fsm_apb_nxt_state = ENUM_ST_IDLE;
    endcase
  end

  always_ff @(posedge i_clk_core) begin : p_ff_csr_reset
    reg_csr_rst_n <= i_rst_n_core;
  end

  // The generated same-clock CSR view uses an asynchronous reset pin.
  // Its driver changes only at a sampled CPU reset edge.
  always_ff @(posedge i_clk_core) begin : p_ff_apb_state
    if (!i_rst_n_core)
      reg_fsm_apb_current_state <= ENUM_ST_IDLE;
    else
      reg_fsm_apb_current_state <= w_fsm_apb_nxt_state;
  end

  always_ff @(posedge i_clk_core) begin : p_ff_apb_response
    if (!i_rst_n_core) begin
      reg_addr <= '0;
      reg_wdata <= '0;
      reg_write <= 1'b0;
      reg_mem_done <= 1'b0;
      reg_mem_error <= 1'b0;
      reg_mem_apb_error <= 1'b0;
      reg_mem_rdata <= '0;
    end else begin
      reg_mem_done <= w_complete;
      if (w_mem_req) begin
        reg_addr <= w_mem_addr;
        reg_wdata <= w_mem_wdata;
        reg_write <= w_mem_write;
      end
      if (w_complete) begin
        reg_mem_error <= w_local & (w_local_invalid | w_local_error);
        reg_mem_apb_error <= ~w_local & i_apb_pslverr;
        reg_mem_rdata <= w_local ? w_local_data : i_apb_prdata;
      end
    end
  end

  m_vlsit_tie #(.PARA_W(32'd32), .PARA_VALUE(LPARA_CSR_VERSION)) u_tie_0 (
      .o_tie(w_version)
  );
  m_vlsit_tie #(.PARA_W(32'd2), .PARA_VALUE(LPARA_CSR_ACCESS)) u_tie_1 (
      .o_tie(w_csr_access)
  );

  m_vlsit_csr_mrv_cpu #(.PARA_ASYNCHRONOUS(0)) u_csr (
      .i_clk_apb(i_clk_core), .i_rst_n_apb(reg_csr_rst_n),
      .i_clk_reg(i_clk_core), .i_rst_n_reg(reg_csr_rst_n),
      .i_apb_psel(w_local_select), .i_apb_penable(reg_fsm_apb_current_state == ENUM_ST_ACCESS),
      .i_apb_pwrite(reg_write), .i_apb_paddr({12'b0, reg_addr[3:0]}),
      .i_apb_pwdata(reg_wdata), .i_apb_pstrb(reg_write ? 4'hf : 4'h0),
      .i_apb_pprot(PARA_APB_PPROT[2:0]), .o_apb_pready(w_local_ready),
      .o_apb_pslverr(w_local_error), .o_apb_prdata(w_local_data),
      .i_protect_en(w_csr_access[0]), .i_slverr_en(w_csr_access[1]),
      .i_mrv_version_ver_major(w_version[31:16]), .i_mrv_version_ver_minor(w_version[15:0]),
      .o_mrv_tmr_cmd_ticks(w_ticks), .i_hw_clr_mrv_tmr_cmd_ticks(w_timer_command),
      .i_mrv_tmr_stat_busy(w_timer_busy), .i_mrv_tmr_stat_expired(reg_timer_expired),
      .o_mrv_irq_window_depth(w_irq_depth), .o_mrv_irq_window_prio(w_irq_floor)
  );

  if (1'b1) begin : gen_timer
    logic [PARA_TIMER_W-1:0] reg_count;
    logic w_tick;
    assign w_timer_busy = |reg_count;

    if (PARA_TIMER_DIV > 1) begin : gen_prescale
      logic [LPARA_TIMER_DIV_W-1:0] reg_div;
      assign w_tick = (reg_div == (LPARA_TIMER_DIV_W'(PARA_TIMER_DIV - 1)));

      always_ff @(posedge i_clk_core) begin : p_ff_timer_divider
        if (!i_rst_n_core || w_timer_command || !w_timer_busy || w_tick)
          reg_div <= '0;
        else
          reg_div <= reg_div + 1'b1;
      end
    end else begin : gen_every_cycle
      assign w_tick = 1'b1;
    end

    always_ff @(posedge i_clk_core) begin : p_ff_timer_count
      if (!i_rst_n_core) begin
        reg_count <= '0;
        reg_timer_expired <= 1'b0;
      end else if (w_timer_command) begin
        reg_count <= w_ticks[PARA_TIMER_W-1:0];
        reg_timer_expired <= 1'b0;
      end else if (w_timer_busy && w_tick) begin
        reg_count <= reg_count - 1'b1;
        if (reg_count == PARA_TIMER_W'(1))
          reg_timer_expired <= 1'b1;
      end
    end
  end
endmodule
