// HDS §6.2, §9.1, §10 and §11. Non-invasive safety properties
// used to classify reset-reachable code coverage holes.
module mrv_cov_hole_properties (
    input logic clk,
    input logic rst_n,
    input logic mem_req,
    input logic [31:0] mem_addr,
    input logic [31:0] apb_addr,
    input logic [1:0] apb_state,
    input logic [15:0] local_capture_addr,
    input logic local_protection_enabled
);
    logic sampled_reset = 1'b0;
    always_ff @(posedge clk) begin
        if (!rst_n) sampled_reset <= 1'b1;
    end
    always_comb begin
        // Word instructions may only launch aligned MMIO transactions.
        p_word_request: assert (!mem_req || mem_addr[1:0] == 0);
        p_protection: assert (!local_protection_enabled);
        if (sampled_reset) begin
            // Addresses captured by the CPU bus adapter are word-aligned.
            p_apb_address: assert (apb_addr[1:0] == 0);
            // The local aperture can capture only its four aligned offsets.
            p_csr_address: assert (local_capture_addr[15:4] == 0 &&
                                   local_capture_addr[1:0] == 0);
            // Reset plus legal transitions never visits the fourth APB encoding.
            p_apb_state: assert (apb_state != 2'b11);
        end
    end
endmodule

bind m_vlsit_mrv_cpu mrv_cov_hole_properties u_dv_cov_hole_properties (
    .clk(i_clk_core), .rst_n(i_rst_n_core),
    .mem_req(w_mem_req), .mem_addr(w_mem_addr), .apb_addr(reg_addr),
    .apb_state(reg_fsm_apb_current_state), .local_capture_addr(u_csr.reg_addr),
    .local_protection_enabled(w_csr_access[0])
);
