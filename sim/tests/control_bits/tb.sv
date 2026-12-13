`timescale 1ns/1ps
module tb;
  parameter bit ENABLE_BIT_IMM = 1'b1;
  parameter bit COMPACT_REGS = 1'b0;
  parameter bit MULTI_CYCLE = 1'b0;

  logic clk = 1'b0;
  logic rst_n = 1'b0;
  logic [31:0] pc, instruction;
  logic psel;

  always #5 clk = ~clk;

  function automatic logic [31:0] bit_instruction(
      input logic [6:0] funct7,
      input logic [2:0] funct3,
      input logic [4:0] rd,
      input logic [4:0] rs1,
      input logic [4:0] index
  );
    return {funct7, index, rs1, funct3, rd, 7'b0010011};
  endfunction

  always_comb begin
    case (pc)
      32'h1000: instruction = bit_instruction(7'b0010100, 3'b001, 5'd2, 5'd0, 5'd31);
      32'h1004: instruction = bit_instruction(7'b0010100, 3'b001, 5'd2, 5'd2, 5'd0);
      32'h1008: instruction = bit_instruction(7'b0100100, 3'b001, 5'd3, 5'd2, 5'd31);
      32'h100c: instruction = bit_instruction(7'b0110100, 3'b001, 5'd4, 5'd2, 5'd0);
      32'h1010: instruction = bit_instruction(7'b0100100, 3'b101, 5'd5, 5'd4, 5'd31);
      32'h1014: instruction = bit_instruction(7'b0100100, 3'b101, 5'd6, 5'd4, 5'd0);
      32'h1018: instruction = 32'h00029463; // bne x5,x0,+8
      32'h101c: instruction = 32'h00100393; // addi x7,x0,1
      32'h1020: instruction = 32'h00031463; // bne x6,x0,+8
      32'h1024: instruction = 32'h00100413; // addi x8,x0,1
      32'h1028: instruction = 32'h00100813; // addi x16,x0,1
      32'h102c: instruction = COMPACT_REGS ? 32'h00002803 : 32'h00000013; // lw x16,0(x0)
      32'h1030: instruction = COMPACT_REGS ? 32'h01002023 : 32'h00000013; // sw x16,0(x0)
      32'h1034: instruction = 32'h00180493; // addi x9,x16,1
      32'h1038: instruction = 32'h00080463; // beq x16,x0,+8
      32'h103c: instruction = 32'h00100513; // addi x10,x0,1
      32'h1040: instruction = 32'h0000006f; // jal x0,0
      default: instruction = '0;
    endcase
  end

  m_vlsit_mrv_cpu #(
      .PARA_BIT_IMM(ENABLE_BIT_IMM),
      .PARA_COMPACT_REGS(COMPACT_REGS),
      .PARA_MULTI_CYCLE(MULTI_CYCLE)
  ) dut (
      .i_clk(clk), .i_rst_n(rst_n), .i_interrupt(1'b0),
      .o_imem_addr(pc), .i_imem_data(instruction),
      .o_paddr(), .o_pwdata(), .i_prdata(32'b0), .o_pwrite(),
      .o_psel(psel), .o_penable(), .i_pready(1'b1)
  );

  task automatic check_register(input logic [4:0] index, input logic [31:0] expected);
    if (dut.u_regfile_0.read_register(index) !== expected)
      $fatal(1, "x%0d expected %h, got %h", index, expected, dut.u_regfile_0.read_register(index));
  endtask

  always @(posedge clk) begin
    if (rst_n && psel) $fatal(1, "Unexpected APB request");
  end

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    wait (pc == 32'h1040);
    @(negedge clk);
    check_register(5'd0, 32'h0);
    check_register(5'd2, ENABLE_BIT_IMM ? 32'h80000001 : 32'h0);
    check_register(5'd3, ENABLE_BIT_IMM ? 32'h00000001 : 32'h0);
    check_register(5'd4, ENABLE_BIT_IMM ? 32'h80000000 : 32'h0);
    check_register(5'd5, ENABLE_BIT_IMM ? 32'h00000001 : 32'h0);
    check_register(5'd6, 32'h0);
    check_register(5'd7, ENABLE_BIT_IMM ? 32'h0 : 32'h1);
    check_register(5'd8, 32'h1);
    check_register(5'd9, COMPACT_REGS ? 32'h0 : 32'h2);
    check_register(5'd10, 32'h1);
    check_register(5'd16, COMPACT_REGS ? 32'h0 : 32'h1);

    rst_n = 1'b0;
    @(negedge clk);
    for (int index = 0; index < 32; index++) check_register(5'(index), 32'h0);

    $display("ALL TESTS PASSED!");
    $finish;
  end

  initial begin
    #1000;
    $fatal(1, "Timed out");
  end
endmodule
