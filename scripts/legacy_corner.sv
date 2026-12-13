// LEG-001 through LEG-004. Use the same legacy instruction image on both CPUs.
`timescale 1ns/1ps

module tb;
  logic clk = 0;
  always #5 clk = !clk;
  logic rst_n = 0;
  logic irq = 0;
  logic [31:0] pc, inst, paddr, pwdata;
  logic psel, pwrite, penable, pready;
  int wait_cycles = 0;
  int transfers = 0;
  int handler_fetches = 0;

  m_vlsit_mrv_cpu dut (
      .i_clk(clk), .i_rst_n(rst_n), .i_interrupt(irq),
      .o_imem_addr(pc), .i_imem_data(inst),
      .o_paddr(paddr), .o_pwdata(pwdata), .i_prdata(32'h55),
      .o_pwrite(pwrite), .o_psel(psel), .o_penable(penable), .i_pready(pready)
  );

  assign pready = psel && penable && (wait_cycles == 8);
  always_comb begin
    case (pc)
      32'h1000: inst = 32'h00900313; // addi x6, zero, 9
      32'h1004: inst = 32'h200002b7; // lui  x5, 0x20000
      32'h1008: inst = 32'h0002a303; // lw   x6, 0(x5)
      32'h100c: inst = 32'h00001237; // lui  x4, 0x1
      32'h1010: inst = 32'h03120213; // addi x4, x4, 0x31
      32'h1014: inst = 32'h000203e7; // jalr x7, x4, 0
      32'h1030: inst = 32'h00100413; // addi x8, zero, 1
      32'h1034: inst = 32'h0000006f; // jal  zero, 0
      32'h0100: inst = 32'h02a00513; // addi x10, zero, 42
      32'h0104: inst = 32'h00008067; // jalr zero, x1, 0
      default: inst = 32'h00000013;  // nop
    endcase
  end

  always @(posedge clk) begin
    if (rst_n) begin
      if (psel && penable) begin
        if (paddr != 32'h2000_0000 || pwrite) $fatal(1, "APB descriptor changed");
        if (pready) transfers <= transfers + 1;
        else begin
          if (dut.u_regfile_0.reg_array[6] != 9) $fatal(1, "Load committed during APB wait");
          wait_cycles <= wait_cycles + 1;
        end
      end
      if (pc == 'h100) handler_fetches <= handler_fetches + 1;
    end
  end

  initial begin
    if ($test$plusargs("wave")) begin
      $dumpfile("legacy_corner.vcd");
      $dumpvars(0, tb);
    end
    repeat (3) @(negedge clk);
    rst_n = 1;
    wait (psel && penable);
    @(negedge clk);
    irq = 1;
    repeat (3) @(negedge clk);
    irq = 0;
    wait (dut.u_regfile_0.reg_array[8] == 1);
    @(negedge clk);
    if (transfers != 1 || handler_fetches == 0 || dut.u_regfile_0.reg_array[6] != 'h55 ||
        dut.u_regfile_0.reg_array[7] != 'h1018 || dut.u_regfile_0.reg_array[10] != 42)
      $fatal(1, "Legacy load/IRQ/return/JALR contract");
    $display("LEGACY CORNER PASS");
    $finish;
  end

  initial begin
    #15000;
    $fatal(1, "Legacy regression watchdog at %08x", pc);
  end
endmodule
