// Vendor-neutral functional ROM read contract. Rewrite contents only in test setup.
`timescale 1ns/1ps

module mrv_rom_model #(
    parameter bit PARA_SYNC = 1'b0,
    parameter logic [31:0] PARA_BASE = 0,
    parameter int unsigned PARA_WORDS = 2048
) (
    input  logic i_clk, i_req,
    input  logic [31:0] i_addr,
    output logic [31:0] o_data
);
  logic [31:0] words [0:PARA_WORDS-1];
  logic [31:0] w_word;
  assign w_word = (i_addr - PARA_BASE) >> 2;

  if (PARA_SYNC) begin : g_sync
    always_ff @(posedge i_clk) begin
      if (i_req) begin
        if (i_addr < PARA_BASE || i_addr[1:0] != 0 || w_word >= PARA_WORDS)
          $fatal(1, "ROM macro request outside the image: %08x", i_addr);
        o_data <= words[w_word];
      end
    end
  end else begin : g_comb
    assign o_data = (i_req && i_addr >= PARA_BASE && i_addr[1:0] == 0 && w_word < PARA_WORDS) ?
                    words[w_word] : 32'b0;
  end
endmodule
