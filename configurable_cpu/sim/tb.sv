// Self-checking HDS regression. See dv_spec.md for the requirements and cases.
`timescale 1ns/1ps

module tb #(
    parameter int SCHEDULE = 1,
    parameter bit VIA_BIU = 1,
    parameter bit ROM_SYNC = 0,
    parameter int TIMER_WIDTH = 3,
    parameter int TIMER_DIV = 2
);
  localparam int LATENCY = SCHEDULE + int'(ROM_SYNC);
  logic clk = 0;
  always #5 clk = ~clk;
  logic rst_n = 0;
  logic [3:0] irq = '0;
  logic [31:0] pc, word_data, paddr, pwdata, prdata;
  logic [3:0] pstrb;
  logic [2:0] pprot;
  logic req, psel, penable, pwrite, pready, pslverr, fault;
  logic inject_error = 0;
  logic [31:0] data_word = 0;
  logic [31:0] held_addr, held_wdata;
  logic held_write;
  int cycle = 0;
  int transfers = 0;
  int wait_count = 0;
  bit setup_seen = 0;
  int trap_entries = 0;
  int first_irq_edge = -1;
  bit irq_macro_collision = 0;
  bit last_req = 0;
  int endpoint_waits = 2;
  bit early_slverr = 0;

  m_vlsit_mrv_cpu #(
      .PARA_MULTI_CYCLE(SCHEDULE != 1), .PARA_MULTI_CYCLES(SCHEDULE),
      .PARA_FETCH_VIA_BIU(VIA_BIU), .PARA_ROM_SYNC(ROM_SYNC),
      .PARA_TIMER_W(TIMER_WIDTH), .PARA_TIMER_DIV(TIMER_DIV)
  ) dut (
      .i_clk_core(clk), .i_rst_n_core(rst_n), .i_int_ext(irq),
      .o_imem_addr(pc), .o_imem_req(req), .i_imem_data(word_data),
      .o_apb_paddr(paddr), .o_apb_pwdata(pwdata), .o_apb_pstrb(pstrb), .o_apb_pprot(pprot),
      .o_apb_pwrite(pwrite), .o_apb_psel(psel), .o_apb_penable(penable),
      .i_apb_prdata(prdata), .i_apb_pready(pready), .i_apb_pslverr(pslverr), .o_sts_fault(fault)
  );
  mrv_rom_model #(.PARA_SYNC(ROM_SYNC)) rom (
      .i_clk(clk), .i_req(req), .i_addr(pc), .o_data(word_data)
  );

  assign pready = psel && penable && (wait_count == endpoint_waits);
  assign pslverr = (inject_error && pready) || (early_slverr && psel && penable && !pready);
  assign prdata = data_word;

  always @(posedge clk) begin
    cycle <= cycle + 1;
    if (!rst_n) begin
      setup_seen <= 0;
      wait_count <= 0;
      transfers <= 0;
      data_word <= 0;
      trap_entries <= 0;
      first_irq_edge <= -1;
    end else begin
      if (dut.w_irq_take) begin
        if (trap_entries == 0) first_irq_edge <= cycle;
        trap_entries <= trap_entries + 1;
      end
      if (penable && !psel) $fatal(1, "APB ACCESS without PSEL");
      if (psel && !penable) begin
        if (setup_seen) $fatal(1, "APB SETUP repeated without ACCESS");
        if (pprot[2]) $fatal(1, "Instruction protection on data access");
        if (paddr[1:0] != 0 || paddr[31:28] == 4'h4) $fatal(1, "Invalid external address");
        if (pstrb != (pwrite ? 4'hf : 4'h0)) $fatal(1, "Bad APB word strobes");
        setup_seen <= 1;
        held_addr <= paddr;
        held_wdata <= pwdata;
        held_write <= pwrite;
        wait_count <= 0;
      end
      if (psel && penable) begin
        if (!setup_seen || held_addr != paddr || held_wdata != pwdata ||
            held_write != pwrite || pstrb != (pwrite ? 4'hf : 4'h0))
          $fatal(1, "APB command changed in ACCESS");
        if (pready) begin
          setup_seen <= 0;
          transfers <= transfers + 1;
          if (pwrite) data_word <= pwdata;
        end else begin
          wait_count <= wait_count + 1;
        end
      end
    end
  end

  function automatic logic [31:0] i_ins(int imm, int rs, int f3, int rd, int opcode);
    return {imm[11:0], rs[4:0], f3[2:0], rd[4:0], opcode[6:0]};
  endfunction

  function automatic logic [31:0] addi(int rd, int rs, int imm);
    return i_ins(imm, rs, 0, rd, 'h13);
  endfunction

  function automatic logic [31:0] lw(int rd, int rs, int offset);
    return i_ins(offset, rs, 2, rd, 3);
  endfunction

  function automatic logic [31:0] sw(int src, int base, int offset);
    return {offset[11:5], src[4:0], base[4:0], 3'b010, offset[4:0], 7'h23};
  endfunction

  function automatic logic [31:0] lui(int rd, int upper_bits);
    return {upper_bits[19:0], rd[4:0], 7'h37};
  endfunction

  function automatic logic [31:0] branch(int f3, int rs1, int rs2, int offset);
    return {offset[12], offset[10:5], rs2[4:0], rs1[4:0], f3[2:0],
            offset[4:1], offset[11], 7'h63};
  endfunction

  function automatic logic [31:0] jal(int rd, int offset);
    return {offset[20], offset[10:1], offset[11], offset[19:12], rd[4:0], 7'h6f};
  endfunction

  function automatic logic [31:0] csr(int f3, int rd, int addr, int src);
    return i_ins(addr, src, f3, rd, 'h73);
  endfunction

  task automatic put(int addr, logic [31:0] instruction);
    rom.words[addr >> 2] = instruction;
  endtask

  task automatic tick;
    @(posedge clk);
    #1;
  endtask

  task automatic reset_program;
    @(negedge clk);
    rst_n = 0;
    inject_error = 0;
    early_slverr = 0;
    endpoint_waits = 2;
    irq = '0;
    for (int idx = 0; idx < 2048; idx++) rom.words[idx] = 32'b0;
    tick();
    tick();
    if (pc !== 'h1000 || fault || psel || req || dut.reg_irq_pending != 0)
      $fatal(1, "Reset state");
  endtask

`ifdef MRV_DV_CAMPAIGN
  `include "campaign_checks.svh"
`endif

  task automatic start_program;
    @(negedge clk);
    rst_n = 1;
  endtask

  task automatic reg_eq(int idx, logic [31:0] expected);
    if (dut.gen_regfile.w_words[idx] !== expected)
      $fatal(1, "x%0d expected %08x got %08x at PC %08x",
             idx, expected, dut.gen_regfile.w_words[idx], pc);
  endtask

  task automatic check_reset_registers;
    for (int idx = 0; idx < 16; idx++)
      reg_eq(idx, 32'b0);
  endtask

  task automatic wait_pc(logic [31:0] expected);
    for (int n = 0; n < 220; n++) begin
      if (pc == expected) return;
      tick();
    end
    $fatal(1, "PC timeout expected %08x got %08x", expected, pc);
  endtask

  task automatic wait_park;
    for (int n = 0; n < 220; n++) begin
      if (dut.reg_parked) return;
      tick();
    end
    $fatal(1, "WFI timeout at PC %08x cause=%08x epc=%08x tval=%08x",
           pc, dut.reg_mcause, dut.reg_mepc, dut.reg_mtval);
  endtask

  task automatic pulse_irq(int idx);
    @(negedge clk);
    irq[idx] = 1;
    repeat (3) tick();
    @(negedge clk);
    irq[idx] = 0;
  endtask

  // T01: boot and consecutive ALU retirement count.
  task automatic check_schedule;
    int start_cycle;
    reset_program();
    put('h1000, addi(1,0,7));
    put('h1004, addi(2,1,-2));
    put('h1008, addi(3,2,4));
    start_program();
    start_cycle = cycle;
    wait_pc('h1004);
    if (cycle - start_cycle != LATENCY) $fatal(1, "First retirement latency");
    reg_eq(1,7);
    wait_pc('h1008);
    if (cycle - start_cycle != 2*LATENCY) $fatal(1, "Sequential retirement latency");
    reg_eq(2,5);
    wait_pc('h100c);
    reg_eq(3,9);
    if (transfers != 0 || fault) $fatal(1, "ALU instruction accessed APB");
  endtask

  // T02: ALU, APB wait/read/write, branches, link and CSR read/modify/write.
  task automatic check_instruction_mix;
    reset_program();
    put('h1000, addi(1,0,7));
    put('h1004, i_ins('h285,1,1,2,'h13));
    put('h1008, i_ins('h481,2,1,3,'h13));
    put('h100c, i_ins('h485,3,5,4,'h13));
    put('h1010, lui(5,'h20000));
    put('h1014, sw(3,5,0));
    put('h1018, lw(6,5,0));
    put('h101c, branch(0,6,3,8));
    put('h1024, branch(1,6,0,8));
    put('h102c, jal(7,8));
    put('h1034, i_ins(13,7,0,8,'h67));
    put('h103c, csr(1,9,'h340,6));
    put('h1040, csr(2,10,'h340,4));
    put('h1044, csr(3,11,'h340,4));
    put('h1048, csr(2,12,'h340,0));
    // The encoded branch target is misaligned, but equal operands make BNE fall through.
    put('h104c, branch(1,6,3,2));
    put('h1050, 'h10500073);
    `ifdef MRV_DV_CAMPAIGN
    dv_trace_case = 2;
    `endif
    start_program();
    wait_park();
    reg_eq(2,39);
    reg_eq(3,37);
    reg_eq(4,1);
    reg_eq(6,37);
    reg_eq(7,'h1030);
    reg_eq(8,'h1038);
    reg_eq(9,0);
    reg_eq(10,37);
    reg_eq(11,37);
    reg_eq(12,36);
    if (transfers != 2 || fault || data_word != 37) $fatal(1, "APB instruction mix");
    `ifdef MRV_DV_CAMPAIGN
    dv_trace_case = 0;
    dv_hit("chk_reference_equivalence_csr_old_value");
    `endif
  endtask

  // T03: sticky PSLVERR and no younger retirement after fault.
  task automatic check_apb_error;
    reset_program();
    put('h1000, lui(5,'h20000));
    put('h1004, addi(6,0,9));
    put('h1008, lw(6,5,0));
    put('h100c, sw(6,5,0));
    inject_error = 1;
    start_program();
    repeat (5*LATENCY+10) tick();
    if (!fault || pc != 'h1008 || psel || req || transfers != 1) $fatal(1, "APB fault halt");
    reg_eq(6,9);
    pulse_irq(0);
    repeat (5) tick();
    if (pc != 'h1008 || !fault || transfers != 1 || trap_entries != 0)
      $fatal(1, "Fault resumed without reset");
    reset_program();
    `ifdef MRV_DV_CAMPAIGN
    dv_hit("chk_reset_collision_clear_fault");
    `endif
  endtask

  // T04â€“T07: precise illegal, misaligned control, local access and ROM bounds traps.
  task automatic check_trap(int case_id, logic [31:0] expected_cause,
                            logic [31:0] expected_epc, logic [31:0] expected_value);
    reset_program();
    put('h100, 'h10500073);
    case (case_id)
      4: put('h1000, addi(16,0,1));
      5: put('h1000, jal(3,2));
      6: begin
        put('h1000, lui(5,'h40000));
        put('h1004, sw(0,5,0));
      end
      7: put('h1000, jal(3,'h1000));
      default: $fatal(1,"invalid trap case");
    endcase
    start_program();
    wait_park();
    if (dut.reg_mcause != expected_cause || dut.reg_mepc != expected_epc ||
        dut.reg_mtval != expected_value || fault || transfers != 0 ||
        (case_id == 5 && dut.gen_regfile.reg_words[3] !== 32'b0))
      $fatal(1, "Trap case %0d got cause %08x epc %08x tval %08x", case_id,
             dut.reg_mcause, dut.reg_mepc, dut.reg_mtval);
  endtask

  // T08: timer truncation, local routing, WFI wake with global MIE clear and cancel.
  task automatic check_timer;
    reset_program();
    put('h1000, lui(5,'h40000));
    put('h1004, lui(1,'h00100));
    put('h1008, csr(1,0,'h304,1));
    put('h100c, addi(2,0,11));
    put('h1010, sw(2,5,4));
    put('h1014, 'h10500073);
    put('h1018, lw(3,5,8));
    put('h101c, sw(0,5,4));
    put('h1020, lw(4,5,8));
    put('h1024, 'h10500073);
    start_program();
    wait_pc('h1024);
    reg_eq(3,1);
    reg_eq(4,0);
    if (fault || transfers != 0 || trap_entries != 0 || dut.reg_timer_expired)
      $fatal(1, "Timer wake/cancel or local routing");
  endtask

  // T09: vectored IRQ, nested preemption and return through both MRET instructions.
  task automatic check_nested;
    reset_program();
    put('h1000, lui(5,'h40000));
    put('h1004, lui(1,'h00030));
    put('h1008, csr(1,0,'h304,1));
    put('h100c, addi(3,0,'h101));
    put('h1010, csr(1,0,'h305,3));
    put('h1014, addi(2,0,8));
    put('h1018, csr(2,0,'h300,2));
    put('h101c, 'h10500073);
    put('h1020, addi(11,0,9));
    put('h1024, 'h10500073);
    put('h140, jal(0,'h100));
    put('h144, jal(0,'hbc));
    put('h200, csr(2,6,'h341,0));
    put('h204, addi(4,0,'h14));
    put('h208, sw(4,5,12));
    put('h20c, csr(2,0,'h300,2));
    put('h210, 'h10500073);
    put('h214, csr(3,0,'h300,2));
    put('h218, sw(0,5,12));
    put('h21c, csr(1,0,'h341,6));
    put('h220, 'h30200073);
    put('h240, addi(12,0,42));
    put('h244, 'h30200073);
    start_program();
    wait_park();
    pulse_irq(1);
    wait_pc('h214);
    wait_park();
    if (dut.w_irq_depth != 1 || dut.w_irq_floor != 4 || trap_entries != 1)
      $fatal(1, "Nested window or low-priority interrupt");
    pulse_irq(0);
    wait_pc('h1024);
    reg_eq(11,9);
    reg_eq(12,42);
    reg_eq(6,'h1020);
    if (trap_entries != 2 || dut.w_irq_depth != 0 || fault || transfers != 0)
      $fatal(1, "Nested unwind");
  endtask

  // T10: reset beats a macro response, or suppresses a combinational request.
  task automatic check_rom_reset;
    reset_program();
    put('h1000, addi(1,0,77));
    put('h1004, addi(2,1,1));
    start_program();
    if (ROM_SYNC) tick();
    @(negedge clk);
    rst_n = 0;
    tick();
    if (pc != 'h1000 || fault || req)
      $fatal(1, "Reset/ROM response collision");
    check_reset_registers();
    start_program();
    wait_pc('h1008);
    reg_eq(2,78);
  endtask

  // T11: reset wins over the local retirement at a PREADY/PSLVERR collision.
  task automatic check_apb_reset;
    reset_program();
    put('h1000, lui(5,'h20000));
    put('h1004, lw(6,5,0));
    put('h1008, 'h10500073);
    inject_error = 1;
    start_program();
    for (int n = 0; n < 90 && !pready; n++) tick();
    if (!pready || !pslverr) $fatal(1, "Missing reset collision stimulus");
    @(negedge clk);
    rst_n = 0;
    tick();
    if (pc != 'h1000 || psel || fault)
      $fatal(1, "Reset/APB response collision");
    check_reset_registers();
  endtask

  // T12: a synchronized IRQ reaching the boundary can cancel a live macro slot.
  task automatic check_irq_rom_collision;
    bit found;
    found = 0;
    for (int offset = 0; offset < LATENCY; offset++) begin
      reset_program();
      put('h100, 'h10500073);
      put('h1000, lui(1,'h10));
      put('h1004, csr(1,0,'h304,1));
      put('h1008, addi(2,0,8));
      put('h100c, csr(2,0,'h300,2));
      for (int addr = 'h1010; addr < 'h10f0; addr += 4) put(addr, addi(9,9,1));
      start_program();
      wait_pc('h1020);
      repeat (offset) tick();
      pulse_irq(0);
      wait_park();
      if (trap_entries != 1 || dut.reg_mcause != 'h80000010 || first_irq_edge < 0)
        $fatal(1, "IRQ stimulus did not trap");
      // With a fixed-latency macro, the request edge is the first cycle of a
      // sequential instruction interval. The subsequent edge is its response.
      if (ROM_SYNC && (dut.reg_mepc >= 'h1020) && irq_macro_collision) begin
        found = 1;
        `ifdef MRV_DV_CAMPAIGN
        if (!dv_handler_fetch || dv_fetched_pc != 'h100 || pc != 'h104 ||
            dut.reg_mepc != dv_irq_oldpc || cycle - first_irq_edge != LATENCY + 1)
          $fatal(1,"Macro IRQ handler fetch, return PC or retirement latency wrong");
        dv_hit("chk_macro_irq_fetch_route");
        dv_hit("chk_macro_irq_old_word_discard");
        dv_hit("chk_macro_irq_saved_pc");
        dv_hit("chk_macro_irq_entry_vector");
        dv_hit("chk_macro_irq_handler_result");
        `endif
      end
    end
    if (ROM_SYNC && !found) $fatal(1, "No macro response/IRQ collision was exercised");
  endtask

  always @(posedge clk) begin
    if (!rst_n) begin
      last_req <= 0;
      irq_macro_collision <= 0;
    end else begin
      last_req <= req;
      if (ROM_SYNC && last_req && dut.w_irq_take) begin
        if (dut.w_inst_valid || req || dut.w_commit)
          $fatal(1, "IRQ failed to discard coincident macro response");
        irq_macro_collision <= 1;
      end
    end
  end

  // T13: carry across adder groups and consecutive writes that feed both operands.
  task automatic check_carry_and_operands;
    reset_program();
    put('h1000, lui(1,'hfffff));
    put('h1004, addi(1,1,-1));  // 0xffffefff
    put('h1008, addi(1,1,1));   // 0xfffff000
    put('h100c, addi(2,0,-1));
    put('h1010, addi(2,2,1));   // 32-bit wrap
    put('h1014, addi(3,0,1));
    put('h1018, addi(4,3,1));
    put('h101c, branch(1,3,4,8));
    put('h1024, lui(5,'h20000));
    put('h1028, sw(4,5,0));
    put('h102c, lw(6,5,0));
    put('h1030, 'h10500073);
    start_program();
    wait_park();
    reg_eq(1, 'hfffff000);
    reg_eq(2, 0);
    reg_eq(6, 2);
    if (transfers != 2 || fault) $fatal(1, "Shared read or carry regression");
  endtask

  // T14: vectored IRQ cause crosses a word-address block boundary in mtvec.
  task automatic check_vector_carry;
    reset_program();
    put('h1000, lui(3,1));
    put('h1004, addi(3,3,-3));  // mtvec = 0x0ffc | 1
    put('h1008, csr(1,0,'h305,3));
    put('h100c, lui(4,'h10));   // enable IRQ cause 16
    put('h1010, csr(1,0,'h304,4));
    put('h1014, addi(2,0,8));
    put('h1018, csr(2,0,'h300,2));
    put('h101c, 'h10500073);
    put('h1020, addi(8,7,1));
    put('h1024, 'h10500073);
    put('h103c, addi(7,0,42));  // 0x0ffc + 4*16
    put('h1040, 'h30200073);
    `ifdef MRV_DV_CAMPAIGN
    dv_trace_case = 14;
    `endif
    start_program();
    wait_park();
    pulse_irq(0);
    wait_pc('h1024);
    reg_eq(7, 42);
    reg_eq(8, 43);
    if (trap_entries != 1 || dut.reg_mepc != 'h1020 || fault)
      $fatal(1, "Vectored interrupt carry regression");
    `ifdef MRV_DV_CAMPAIGN
    dv_trace_case = 0;
    `endif
  endtask

  initial begin
    if ($test$plusargs("trace")) begin
      forever begin
        @(posedge clk);
        if (rst_n && (dut.w_fetch_accept || dut.w_commit ||
                      dut.w_exec_trap || dut.w_local_trap))
          $display("edge=%0d pc=%08x word=%08x op=%0d commit=%0b trap=%0b value=%08x",
                   cycle, pc, word_data, dut.w_ex[dut.LPARA_EX_OP+:4], dut.w_commit,
                   dut.w_exec_trap, dut.w_ex[dut.LPARA_EX_VALUE+:32]);
      end
    end
  end

  initial begin
    if ($test$plusargs("wave")) begin
      $dumpfile("fetch_regression.vcd");
      $dumpvars(0, tb);
    end
    `ifdef MRV_DV_CAMPAIGN
    dv_open_trace();
    if ($test$plusargs("timer_boundary")) begin
      dv_timer_boundary();
      dv_close_trace();
      $display("DV TIMER PASS W=%0d DIV=%0d", TIMER_WIDTH, TIMER_DIV);
      $finish;
    end
    `endif
    check_schedule();
    `ifdef MRV_DV_CAMPAIGN
    dv_hit("chk_control_flow_cycle_count");
    dv_hit("chk_configuration_accepted_profile");
    `endif
    check_instruction_mix();
    check_apb_error();
    `ifdef MRV_DV_CAMPAIGN
    dv_hit("chk_error_halt_matched_error");
    dv_hit("chk_error_halt_faulting_pc");
    dv_hit("chk_error_halt_no_writeback");
    dv_hit("chk_error_halt_no_irq_until_reset");
    `endif
    check_trap(4, 2, 'h1000, addi(16,0,1));
    `ifdef MRV_DV_CAMPAIGN
    dv_hit("chk_isa_faults_bad_rd_trap");
    `endif
    check_trap(5, 0, 'h1000, 'h1002);
    check_trap(6, 7, 'h1004, 'h40000000);
    check_trap(7, 1, 'h2000, 'h2000);
    check_timer();
    `ifdef MRV_DV_CAMPAIGN
    dv_hit("chk_timer_wfi_write_cancel");
    dv_hit("chk_timer_wfi_wfi_resume");
    dv_hit("chk_timer_wfi_local_isolation");
    `endif
    check_nested();
    `ifdef MRV_DV_CAMPAIGN
    dv_hit("chk_nested_irq_return_context");
    `endif
    check_rom_reset();
    `ifdef MRV_DV_CAMPAIGN
    dv_hit("chk_reset_collision_restart_pc");
    if (ROM_SYNC) dv_hit("chk_reset_collision_cancel_word");
    `endif
    check_apb_reset();
    `ifdef MRV_DV_CAMPAIGN
    dv_hit("chk_reset_collision_no_apb_retire");
    `endif
    check_irq_rom_collision();
    check_carry_and_operands();
    check_vector_carry();
    `ifdef MRV_DV_CAMPAIGN
    dv_control_and_bus();
    dv_extra_traps();
    dv_nested_cap();
    dv_irq_reset();
    dv_timer_boundary();
    dv_close_trace();
    `endif
    $display("HDS PASS schedule=%0d via_biu=%0d macro=%0d (14 cases)", SCHEDULE,VIA_BIU,ROM_SYNC);
    $finish;
  end
  initial begin
    #250000;
    $fatal(1, "HDS regression watchdog");
  end
endmodule
