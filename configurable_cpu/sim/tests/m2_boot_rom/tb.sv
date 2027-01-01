// Self-checking integration test for the assembled M2 boot ROM.
`timescale 1ns/1ps

module tb;
  localparam logic [31:0] ROM_BASE = 32'h0000_0000;
  localparam int unsigned ROM_BYTES = 8192;
  localparam logic [31:0] RESET_VECTOR = 32'h0000_1000;
  localparam logic [31:0] TRAP_VECTOR = 32'h0000_0100;
  localparam logic [31:0] BOOT_ENABLE = 32'h1000_0000;
  localparam logic [31:0] BOOT_ACK = 32'h1000_0004;
  localparam logic [31:0] BOOT_DONE = 32'h1000_0008;

  logic clk = 1'b0;
  logic rst_n = 1'b0;
  always #5 clk = ~clk;

  logic fetch_req, psel, penable, pwrite, pready, pslverr, fault;
  logic [31:0] fetch_addr, instruction, paddr, pwdata, prdata;
  logic [3:0] pstrb;
  logic [2:0] pprot;

  int ack_delay = 0;
  bit ack_error = 0;
  bit good_ack = 1;
  logic setup_seen, enabled, done, error_seen;
  int waits, observed_waits, transfers;
  logic [71:0] descriptor, held_descriptor;

  m_vlsit_mrv_cpu #(
      .PARA_MULTI_CYCLE(1), .PARA_MULTI_CYCLES(2),
      .PARA_FETCH_VIA_BIU(1), .PARA_ROM_SYNC(0),
      .PARA_ROM_BASE(ROM_BASE), .PARA_ROM_BYTES(ROM_BYTES),
      .PARA_RESET_VECTOR(RESET_VECTOR), .PARA_INT_VECTOR(TRAP_VECTOR)
  ) dut (
      .i_clk_core(clk), .i_rst_n_core(rst_n), .i_int_ext(4'b0),
      .o_imem_req(fetch_req), .o_imem_addr(fetch_addr), .i_imem_data(instruction),
      .o_apb_psel(psel), .o_apb_penable(penable), .o_apb_pwrite(pwrite),
      .o_apb_paddr(paddr), .o_apb_pwdata(pwdata), .o_apb_pstrb(pstrb),
      .o_apb_pprot(pprot), .i_apb_prdata(prdata), .i_apb_pready(pready),
      .i_apb_pslverr(pslverr), .o_sts_fault(fault)
  );

  mrv_rom_model #(.PARA_SYNC(0), .PARA_BASE(ROM_BASE), .PARA_WORDS(ROM_BYTES / 4)) rom (
      .i_clk(clk), .i_req(fetch_req), .i_addr(fetch_addr), .o_data(instruction)
  );

  assign descriptor = {paddr, pwdata, pwrite, pstrb, pprot};
  assign pready = psel && penable && (paddr != BOOT_ACK || waits == ack_delay);
  assign pslverr = pready && paddr == BOOT_ACK && ack_error;
  assign prdata = (paddr == BOOT_ACK && enabled && good_ack) ? 32'd1 : 32'd0;

  always @(posedge clk) begin
    if (!rst_n) begin
      setup_seen <= 0;
      held_descriptor <= '0;
      enabled <= 0;
      done <= 0;
      error_seen <= 0;
      waits <= 0;
      observed_waits <= 0;
      transfers <= 0;
    end else begin
      if (fault && (fetch_req || psel || penable))
        $fatal(1, "Faulted core issued a fetch or APB transfer");
      if (penable && !psel)
        $fatal(1, "APB ACCESS without PSEL");

      if (psel && !penable) begin
        if (setup_seen || pprot != 3'b001 || pstrb != (pwrite ? 4'hf : 4'h0))
          $fatal(1, "Bad APB SETUP at %08x", paddr);
        case (transfers)
          0: if (paddr != BOOT_ENABLE || !pwrite || pwdata != 32'd1)
            $fatal(1, "Expected BOOT_ENABLE write");
          1: if (paddr != BOOT_ACK || pwrite || !enabled)
            $fatal(1, "Expected BOOT_ACK read after enable");
          2: if (paddr != BOOT_DONE || !pwrite || pwdata != 32'd1 ||
                 error_seen || !good_ack)
            $fatal(1, "Unexpected BOOT_DONE write");
          default: $fatal(1, "Unexpected APB SETUP after boot");
        endcase
        setup_seen <= 1;
        held_descriptor <= descriptor;
        waits <= 0;
      end else if (psel && penable) begin
        if (!setup_seen || descriptor !== held_descriptor)
          $fatal(1, "APB descriptor changed between SETUP and ACCESS");
        if (pready) begin
          setup_seen <= 0;
          transfers <= transfers + 1;
          if (pslverr)
            error_seen <= 1;
          else if (paddr == BOOT_ENABLE)
            enabled <= 1;
          else if (paddr == BOOT_DONE)
            done <= 1;
        end else begin
          if (paddr != BOOT_ACK || done || fault)
            $fatal(1, "Unexpected activity during BOOT_ACK wait");
          waits <= waits + 1;
          observed_waits <= observed_waits + 1;
        end
      end else if (setup_seen) begin
        $fatal(1, "APB request dropped before completion");
      end
    end
  end

  task automatic reset_and_start(int delay_edges, bit inject_error, bit ack_value);
    @(negedge clk);
    rst_n = 0;
    ack_delay = delay_edges;
    ack_error = inject_error;
    good_ack = ack_value;
    repeat (3) @(negedge clk);
    if (fault || enabled || done || transfers != 0)
      $fatal(1, "Reset did not clear the core fault and endpoint state");
    rst_n = 1;
    #1;
    if (!fetch_req || fetch_addr != RESET_VECTOR)
      $fatal(1, "First ROM request after reset was not at the reset vector");
  endtask

  task automatic check_success(int expected_waits);
    for (int cycle = 0; cycle < 300 && !done; cycle++) @(negedge clk);
    if (!done || !enabled || fault || error_seen ||
        transfers != 3 || observed_waits != expected_waits)
      $fatal(1, "Boot failed: done=%0b fault=%0b transfers=%0d waits=%0d",
             done, fault, transfers, observed_waits);
    repeat (8) begin
      @(negedge clk);
      if (psel || penable || fault || transfers != 3)
        $fatal(1, "Unexpected bus activity or fault after boot completion");
    end
  endtask

  initial begin
    for (int word_index = 0; word_index < ROM_BYTES / 4; word_index++)
      rom.words[word_index] = 32'b0;
    $readmemh("imem.hex", rom.words);
    if (rom.words[RESET_VECTOR / 4] == 0 || rom.words[TRAP_VECTOR / 4] == 0)
      $fatal(1, "Image is missing a reset or trap instruction");

    reset_and_start(0, 0, 1);
    check_success(0);
    $display("PASS normal boot (3 APB completions, 0 wait edges)");

    reset_and_start(5, 0, 1);
    check_success(5);
    $display("PASS delayed acknowledgement (5 ACCESS wait edges, one boot-done write)");

    reset_and_start(2, 1, 1);
    for (int cycle = 0; cycle < 300 && !fault; cycle++) @(negedge clk);
    if (!fault || !error_seen || !enabled || done ||
        transfers != 2 || observed_waits != 2)
      $fatal(1, "Expected sticky fault on the stalled BOOT_ACK read");
    repeat (8) begin
      @(negedge clk);
      if (!fault || fetch_req || psel || penable || done || transfers != 2)
        $fatal(1, "Fault halt did not persist with instruction and APB traffic stopped");
    end
    $display("PASS APB fault (2 wait edges, sticky halt, no boot-done write)");

    reset_and_start(0, 0, 1);
    check_success(0);
    $display("PASS reset recovery (fault cleared, same ROM booted again)");

    reset_and_start(0, 0, 0);
    for (int cycle = 0; cycle < 300 && transfers != 2; cycle++) @(negedge clk);
    if (transfers != 2 || !enabled || fault || done)
      $fatal(1, "Expected completed read with acknowledgement low");
    repeat (16) begin
      @(negedge clk);
      if (psel || fault || done || transfers != 2)
        $fatal(1, "Bad acknowledgement should park without writing boot-done");
    end
    $display("PASS acknowledgement value rejected by firmware");
    $display("M2 BOOT ROM PASS");
    $finish;
  end

  initial begin
    if ($test$plusargs("wave")) begin
      $dumpfile("boot_rom.vcd");
      $dumpvars(1, tb);
    end
  end

  initial begin
    #15000;
    $fatal(1, "Boot ROM simulation watchdog expired");
  end
endmodule
