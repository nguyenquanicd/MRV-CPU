// Passive verification recorder. Pin contract: HDS §6.2 and Arm IHI 0024 Issue D §3.
`timescale 1ns/1ps

module mrv_apb_monitor (
    input logic clk,
    input logic rst_n,
    input logic select,
    input logic enable,
    input logic ready,
    input logic error,
    input logic write_req,
    input logic [31:0] address,
    input logic [31:0] write_data,
    input logic [31:0] read_data,
    input logic [3:0] strobes,
    input logic [2:0] protection
);
  int trace_file;
  int sample_number = 0;

  initial begin
    trace_file = $fopen("apb_samples.csv", "w");
    if (trace_file == 0)
      $fatal(1, "APB monitor could not open its trace");
    $fdisplay(trace_file,
        "sample,reset_n,select,enable,ready,error,write,address,write_data,read_data,strobes,protection");
  end

  always @(posedge clk) begin
    $fdisplay(trace_file, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",
        sample_number, rst_n, select, enable, ready, error, write_req, address,
        write_data, read_data, strobes, protection);
    sample_number <= sample_number + 1;
  end

  final $fclose(trace_file);
endmodule

bind m_vlsit_mrv_cpu mrv_apb_monitor u_dv_apb_monitor (
    .clk(i_clk_core), .rst_n(i_rst_n_core), .select(o_apb_psel),
    .enable(o_apb_penable), .ready(i_apb_pready), .error(i_apb_pslverr),
    .write_req(o_apb_pwrite), .address(o_apb_paddr), .write_data(o_apb_pwdata),
    .read_data(i_apb_prdata), .strobes(o_apb_pstrb), .protection(o_apb_pprot)
);
