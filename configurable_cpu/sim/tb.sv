// Self-checking HDS regression. See dv_spec.md for the requirements and cases.
`timescale 1ns/1ps

module tb #(
    parameter int SCHEDULE = 1,
    parameter bit VIA_BIU = 1,
    parameter bit ROM_SYNC = 0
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

  m_vlsit_mrv_cpu #(
      .PARA_MULTI_CYCLE(SCHEDULE != 1), .PARA_MULTI_CYCLES(SCHEDULE),
      .PARA_FETCH_VIA_BIU(VIA_BIU), .PARA_ROM_SYNC(ROM_SYNC),
      .PARA_TIMER_W(3), .PARA_TIMER_DIV(2)
  ) dut (
      .i_clk(clk), .i_rst_n(rst_n), .i_interrupt(irq),
      .o_imem_addr(pc), .o_imem_req(req), .i_imem_data(word_data),
      .o_paddr(paddr), .o_pwdata(pwdata), .o_pstrb(pstrb), .o_pprot(pprot),
      .o_pwrite(pwrite), .o_psel(psel), .o_penable(penable),
      .i_prdata(prdata), .i_pready(pready), .i_pslverr(pslverr), .o_fault(fault)
  );
  mrv_rom_model #(.PARA_SYNC(ROM_SYNC)) rom (
      .i_clk(clk), .i_req(req), .i_addr(pc), .o_data(word_data)
  );

  assign pready = psel && penable && (wait_count == 2);
  assign pslverr = inject_error && pready;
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
      if (dut.u_core.w_irq_take) begin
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
    irq = '0;
    for (int idx = 0; idx < 2048; idx++) rom.words[idx] = 32'b0;
    tick();
    tick();
    if (pc !== 'h1000 || fault || psel || req || dut.u_core.reg_irq_pending != 0)
      $fatal(1, "Reset state");
  endtask

  task automatic start_program;
    @(negedge clk);
    rst_n = 1;
  endtask

  task automatic reg_eq(int idx, logic [31:0] expected);
    if (dut.u_core.u_regfile.reg_words[idx] !== expected ||
        !dut.u_core.u_regfile.reg_valid[idx])
      $fatal(1, "x%0d expected %08x got %08x at PC %08x",
             idx, expected, dut.u_core.u_regfile.reg_words[idx], pc);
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
      if (dut.u_core.reg_parked) return;
      tick();
    end
    $fatal(1, "WFI timeout at PC %08x cause=%08x epc=%08x tval=%08x",
           pc, dut.u_core.reg_mcause, dut.u_core.reg_mepc, dut.u_core.reg_mtval);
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
    put('h104c, 'h10500073);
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
  endtask

  // T04–T07: precise illegal, misaligned control, local access and ROM bounds traps.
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
    if (dut.u_core.reg_mcause != expected_cause || dut.u_core.reg_mepc != expected_epc ||
        dut.u_core.reg_mtval != expected_value || fault || transfers != 0 ||
        (case_id == 5 && dut.u_core.u_regfile.reg_valid[3]))
      $fatal(1, "Trap case %0d got cause %08x epc %08x tval %08x", case_id,
             dut.u_core.reg_mcause, dut.u_core.reg_mepc, dut.u_core.reg_mtval);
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
    if (fault || transfers != 0 || trap_entries != 0 || dut.u_biu.o_timer_expired)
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
    if (dut.u_biu.o_irq_depth != 1 || dut.u_biu.o_irq_floor != 4 || trap_entries != 1)
      $fatal(1, "Nested window or low-priority interrupt");
    pulse_irq(0);
    wait_pc('h1024);
    reg_eq(11,9);
    reg_eq(12,42);
    reg_eq(6,'h1020);
    if (trap_entries != 2 || dut.u_biu.o_irq_depth != 0 || fault || transfers != 0)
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
    if (pc != 'h1000 || dut.u_core.u_regfile.reg_valid != 0 || fault || req)
      $fatal(1, "Reset/ROM response collision");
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
    if (pc != 'h1000 || psel || fault || dut.u_core.u_regfile.reg_valid != 0)
      $fatal(1, "Reset/APB response collision");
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
      if (trap_entries != 1 || dut.u_core.reg_mcause != 'h80000010 || first_irq_edge < 0)
        $fatal(1, "IRQ stimulus did not trap");
      // With a fixed-latency macro, the request edge is the first cycle of a
      // sequential instruction interval. The subsequent edge is its response.
      if (ROM_SYNC && (dut.u_core.reg_mepc >= 'h1020) && irq_macro_collision)
        found = 1;
    end
    if (ROM_SYNC && !found) $fatal(1, "No macro response/IRQ collision was exercised");
  endtask

  always @(posedge clk) begin
    if (!rst_n) begin
      last_req <= 0;
      irq_macro_collision <= 0;
    end else begin
      last_req <= req;
      if (ROM_SYNC && last_req && dut.u_core.w_irq_take) begin
        if (dut.w_inst_valid || req || dut.u_core.w_commit)
          $fatal(1, "IRQ failed to discard coincident macro response");
        irq_macro_collision <= 1;
      end
    end
  end

  initial begin
    if ($test$plusargs("trace")) begin
      forever begin
        @(posedge clk);
        if (rst_n && (dut.u_core.w_fetch_accept || dut.u_core.w_commit ||
                      dut.u_core.w_exec_trap || dut.u_core.w_local_trap))
          $display("edge=%0d pc=%08x word=%08x op=%0d commit=%0b trap=%0b value=%08x",
                   cycle, pc, word_data, dut.u_core.w_ex.op, dut.u_core.w_commit,
                   dut.u_core.w_exec_trap, dut.u_core.w_ex.value);
      end
    end
  end

  initial begin
    if ($test$plusargs("wave")) begin
      $dumpfile("fetch_regression.vcd");
      $dumpvars(0, tb);
    end
    check_schedule();
    check_instruction_mix();
    check_apb_error();
    check_trap(4, 2, 'h1000, addi(16,0,1));
    check_trap(5, 0, 'h1000, 'h1002);
    check_trap(6, 7, 'h1004, 'h40000000);
    check_trap(7, 1, 'h2000, 'h2000);
    check_timer();
    check_nested();
    check_rom_reset();
    check_apb_reset();
    check_irq_rom_collision();
    $display("HDS PASS schedule=%0d via_biu=%0d macro=%0d (12 cases)", SCHEDULE,VIA_BIU,ROM_SYNC);
    $finish;
  end
  initial begin
    #80000;
    $fatal(1, "HDS regression watchdog");
  end
endmodule
