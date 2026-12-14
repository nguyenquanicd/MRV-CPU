// Coverage campaign assertions. HDS §6.2, §8, §9, §10, §11, §12 and §15.
// DUE: every bounded wait fails the simulation; checkpoint lines only follow a check.
int dv_trace_case = 0;
int dv_trace_file;
logic [31:0] dv_held_word, dv_irq_oldpc;
bit dv_handler_fetch, dv_first_request;
logic [31:0] dv_fetched_pc;

task automatic dv_hit(string id);
  $display("DV_CHECK %s", id);
endtask

task automatic dv_open_trace;
  dv_trace_file = $fopen("architecture.csv", "w");
  if (dv_trace_file == 0) $fatal(1,"Cannot open architectural trace");
  $fdisplay(dv_trace_file, "case_id,edge,kind,pc,word,write,rd,data,next_pc,cause");
endtask

task automatic dv_close_trace;
  $fclose(dv_trace_file);
endtask

always @(posedge clk) begin : p_dv_observe
  logic [31:0] instruction, old_pc, write_data;
  logic [3:0] rd;
  int old_cycle, case_id;
  bit commit, irq_taken, write_rd;
  if (!rst_n) begin
    dv_handler_fetch = 0;
    dv_first_request = 1;
    dv_held_word = 0;
  end else begin
    if (dv_first_request && req) begin
      if (pc != 'h1000) $fatal(1,"First qualified request was not reset vector");
      dv_first_request = 0;
      dv_hit("chk_control_flow_boot_pc");
    end
    if (req && pc == 'h100) begin
      dv_handler_fetch = 1;
      dv_fetched_pc = pc;
    end
    if (dut.w_irq_take) dv_irq_oldpc = pc;
    if (dut.w_fetch_accept && !dut.w_inst_error) dv_held_word = word_data;

    case_id = dv_trace_case;
    if (case_id != 0) begin
      instruction = dv_held_word;
      old_pc = pc;
      old_cycle = cycle;
      commit = dut.w_commit;
      irq_taken = dut.w_irq_take;
      write_rd = dut.w_rf_write && dut.w_rf_rd != 0;
      rd = dut.w_rf_rd;
      write_data = dut.w_rf_data;
      if (commit || irq_taken) begin
        #1;
        if (commit && write_rd && dut.gen_regfile.w_words[rd] != write_data)
          $fatal(1,"Retirement writeback did not reach the register array");
        $fdisplay(dv_trace_file, "%0d,%0d,%0d,%08x,%08x,%0b,%0d,%08x,%08x,%08x",
                  case_id, old_cycle, irq_taken, old_pc, instruction, write_rd, rd,
                  write_data, pc, dut.reg_mcause);
      end
    end
  end
end

task automatic dv_control_and_bus;
  int wait_target, seed;
  if (!$value$plusargs("dv_seed=%d",seed)) seed = 11;
  // Fixed reproducible scenarios, including zero and multiple ACCESS waits.
  for (int trial = 0; trial < 3; trial++) begin
    case (trial)
      0: wait_target = 0;
      1: wait_target = 1 + (seed % 3);
      default: wait_target = 6 + (seed % 3);
    endcase
    reset_program();
    endpoint_waits = wait_target;
    early_slverr = 1;
    put('h1000,lui(5,'h20000));
    put('h1004,addi(3,0,77+trial));
    put('h1008,sw(3,5,0));
    put('h100c,lw(6,5,0));
    put('h1010,'h10500073);
    $display("DV_BUS_BEGIN trial=%0d edge=%0d waits=%0d", trial, cycle, wait_target);
    start_program();
    for (int n=0; n<140 && !dut.reg_parked; n++) begin
      if (psel && penable && !pready) begin
        #1;
        if (dut.w_commit || fault || (pc != 'h1008 && pc != 'h100c))
          $fatal(1,"APB wait produced a premature commit or fault");
        if (!pwrite && dut.gen_regfile.w_words[6] != 0)
          $fatal(1,"Load destination changed during wait");
        if (pslverr) dv_hit("chk_error_halt_wait_ignore_error");
        dv_hit("chk_legal_bus_fuzz_no_early_commit");
      end
      tick();
    end
    if (!dut.reg_parked || fault || transfers != 2 || data_word != 32'(77+trial))
      $fatal(1,"Wait sweep did not finish with exactly two successful commands");
    reg_eq(6,32'(77+trial));
    $display("DV_BUS_END trial=%0d edge=%0d", trial, cycle);
  end

  reset_program();
  endpoint_waits = 12;
  put('h100,'h10500073);
  put('h1000,lui(5,'h20000));
  put('h1004,lui(1,'h10));
  put('h1008,csr(1,0,'h304,1));
  put('h100c,addi(2,0,8));
  put('h1010,csr(2,0,'h300,2));
  put('h1014,lw(6,5,0));
  put('h1018,addi(7,0,1));
  start_program();
  for (int n=0; n<140 && !(penable && !pready); n++) tick();
  if (!penable || pready) $fatal(1,"Missing IRQ/APB wait stimulus");
  pulse_irq(0);
  repeat (2) tick();
  if (!psel || pready || trap_entries != 0 || !dut.reg_irq_pending[0] || fault)
    $fatal(1,"IRQ did not remain pending during ACCESS wait");
  dv_hit("chk_nested_irq_pending_retention");
  wait_park();
  if (transfers != 1 || trap_entries != 1 || dut.reg_mepc != 'h1018 ||
      dut.reg_mcause != 'h80000010 || pc != 'h104 || dut.gen_regfile.w_words[7] != 0)
    $fatal(1,"IRQ admitted before the APB load retired, or next instruction executed");
  dv_hit("chk_control_flow_irq_after_io");
endtask

task automatic dv_extra_traps;
  reset_program();
  put('h100,'h10500073);
  put('h1000,'hffffffff);
  start_program();
  wait_park();
  if (dut.reg_mcause != 2 || dut.reg_mepc != 'h1000 || dut.reg_mtval != 'hffffffff)
    $fatal(1,"Reserved opcode did not enter precise illegal-instruction trap");
  dv_hit("chk_isa_faults_bad_opcode_trap");

  reset_program();
  put('h100,'h10500073);
  put('h1000,lui(5,1));
  put('h1004,i_ins(3,5,0,6,'h67));
  start_program();
  wait_park();
  if (dut.reg_mcause != 0 || dut.reg_mepc != 'h1004 || dut.reg_mtval != 'h1002 ||
      dut.gen_regfile.w_words[6] != 0)
    $fatal(1,"Misaligned JALR produced wrong cause/target or wrote its link");
  dv_hit("chk_isa_faults_jalr_no_link");

  reset_program();
  put('h100,'h10500073);
  put('h1000,lui(5,'h20000));
  put('h1004,lw(6,5,2));
  start_program();
  wait_park();
  if (dut.reg_mcause != 4 || dut.reg_mepc != 'h1004 || dut.reg_mtval != 'h20000002 ||
      transfers != 0 || dut.gen_regfile.w_words[6] != 0 || fault)
    $fatal(1,"Unaligned load issued an APB command or produced wrong trap");
  dv_hit("chk_isa_faults_misaligned_mmio");

  reset_program();
  put('h100,'h10500073);
  put('h1000,jal(0,'hffc));
  put('h1ffc,addi(7,0,33));
  start_program();
  wait_park();
  reg_eq(7,33);
  if (dut.reg_mcause != 1 || dut.reg_mepc != 'h2000 || dut.reg_mtval != 'h2000 || transfers != 0)
    $fatal(1,"Last mapped or first unmapped ROM word failed bounds behavior");
  dv_hit("chk_configuration_boundary_map");
  dv_hit("chk_isa_faults_bounds_mepc");
endtask

task automatic dv_nested_cap;
  reset_program();
  put('h1000,lui(5,'h40000));
  put('h1004,lui(1,'h70));
  put('h1008,csr(1,0,'h304,1));
  put('h100c,addi(3,0,'h101));
  put('h1010,csr(1,0,'h305,3));
  put('h1014,addi(2,0,8));
  put('h1018,csr(2,0,'h300,2));
  put('h101c,'h10500073);
  put('h1020,addi(9,0,1));
  put('h140,'h10500073);
  put('h144,jal(0,'hbc));
  put('h148,'h10500073);
  put('h200,addi(4,0,'h20));
  put('h204,sw(4,5,12));
  put('h208,csr(2,0,'h300,2));
  put('h20c,addi(4,0,16));
  put('h210,addi(4,4,-1));
  put('h214,branch(1,4,0,-4));
  put('h218,csr(3,0,'h300,2));
  put('h21c,sw(0,5,12));
  put('h220,'h30200073);
  start_program();
  wait_park();
  pulse_irq(1);
  wait_pc('h210);
  @(negedge clk);
  irq = 4'b0101;
  repeat (4) tick();
  @(negedge clk);
  irq = '0;
  if (trap_entries != 1 || dut.w_irq_depth != 2 || (dut.reg_irq_pending & 4'b0101) != 4'b0101)
    $fatal(1,"Depth cap did not retain both IRQ edges");
  dv_hit("chk_nested_irq_depth_limit");
  wait_park();
  if (pc != 'h144 || dut.reg_mcause != 'h80000010 || dut.reg_mepc != 'h1020 ||
      trap_entries != 2 || !dut.reg_irq_pending[2] || dut.w_irq_depth != 0 ||
      dut.gen_regfile.w_words[9] != 0)
    $fatal(1,"Unwind failed to deliver highest pending source first");
  dv_hit("chk_nested_irq_deferred_irq");
  dv_hit("chk_nested_irq_source_priority");
endtask

task automatic dv_irq_reset;
  reset_program();
  put('h100,'h10500073);
  put('h1000,lui(1,'h10));
  put('h1004,csr(1,0,'h304,1));
  put('h1008,addi(2,0,8));
  put('h100c,csr(2,0,'h300,2));
  for (int addr='h1010; addr<'h10f0; addr+=4) put(addr,addi(9,9,1));
  start_program();
  wait_pc('h1020);
  @(negedge clk);
  irq[0] = 1;
  for (int n=0; n<40 && !dut.w_irq_take; n++) @(negedge clk);
  if (!dut.w_irq_take) $fatal(1,"No eligible IRQ at reset injection");
  rst_n = 0;
  irq = 0;
  tick();
  if (trap_entries != 0 || pc != 'h1000 || dut.reg_mcause != 0 || fault || req ||
      dut.reg_irq_pending != 0)
    $fatal(1,"Reset failed to suppress the eligible IRQ");
  check_reset_registers();
  dv_hit("chk_reset_collision_no_irq_entry");
endtask

task automatic dv_timer_boundary;
  reset_program();
  put('h1000,lui(5,'h40000));
  put('h1004,addi(3,0,1));
  put('h1008,sw(3,5,4));
  put('h100c,'h10500073);
  start_program();
  for (int n=0; n<140 && !dut.w_timer_command; n++) tick();
  if (!dut.w_timer_command) $fatal(1,"One-tick timer command did not arrive");
  tick();
  if (!dut.w_timer_busy || dut.reg_timer_expired)
    $fatal(1,"Timer did not load a new tick");
  for (int n=1; n<=TIMER_DIV; n++) begin
    tick();
    if (dut.reg_timer_expired != (n==TIMER_DIV) || dut.w_timer_busy != (n!=TIMER_DIV))
      $fatal(1,"Timer tick boundary differs from HDS");
  end
  if (transfers != 0) $fatal(1,"Local timer went to external APB");
  dv_hit("chk_timer_wfi_exact_expiry");

  reset_program();
  put('h1000,lui(5,'h40000));
  put('h1004,addi(3,0,-1));
  put('h1008,sw(3,5,4));
  put('h100c,sw(0,5,4));
  put('h1010,'h10500073);
  start_program();
  for (int n=0; n<140 && !dut.w_timer_command; n++) tick();
  if (!dut.w_timer_command) $fatal(1,"Maximum timer command did not arrive");
  tick();
  if (!dut.w_timer_busy || dut.reg_timer_expired ||
      dut.gen_timer.reg_count !== {TIMER_WIDTH{1'b1}})
    $fatal(1,"Maximum effective timer load incorrect");
  wait_park();
  if (dut.w_timer_busy || dut.reg_timer_expired || transfers != 0)
    $fatal(1,"Cancel after maximum load did not clear timer locally");
  dv_hit("chk_timer_wfi_max_program");
endtask
