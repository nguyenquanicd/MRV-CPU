// Read-only waveform sampler for the G3 priority scenarios.
// The retained VCD windows are extracted from these actual sampled values.
`timescale 1ns/1ps

module mrv_priority_wave_samples(
    input logic clk, rst_n, req, psel, penable, pready, pslverr, fault,
    input logic write_request, commit, irq_take, last_req, exec_trap,
    input logic timer_command, timer_expired, timer_busy,
    input logic [31:0] pc, instr, paddr, pwdata, prdata, cause, epc,
    input logic [3:0] irq, pending, strobes,
    input logic [2:0] irq_depth,
    input int cycle, trace_case
);
    int file_id;
    initial begin
        file_id = $fopen("priority_samples.csv", "w");
        if (!file_id) $fatal(1,"Unable to open the priority waveform sample file");
        $fdisplay(file_id, "time_ns,cycle,trace_case,rst_n,req,psel,penable,pready,pslverr,fault,write_request,commit,irq_take,last_req,exec_trap,timer_command,timer_expired,timer_busy,pc,instr,paddr,pwdata,prdata,cause,epc,irq,pending,strobes,irq_depth");
    end
    always @(posedge clk)
        $fdisplay(file_id, "%0d,%0d,%0d,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0b,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",
                 $time,cycle,trace_case,rst_n,req,psel,penable,pready,pslverr,fault,
                 write_request,commit,irq_take,last_req,exec_trap,timer_command,
                 timer_expired,timer_busy,pc,instr,paddr,pwdata,prdata,cause,epc,
                 irq,pending,strobes,irq_depth);
    final $fclose(file_id);
endmodule

bind tb mrv_priority_wave_samples u_dv_priority_wave_samples (
    .clk(clk), .rst_n(rst_n), .req(req), .psel(psel), .penable(penable),
    .pready(pready), .pslverr(pslverr), .fault(fault), .write_request(pwrite),
    .commit(dut.w_commit), .irq_take(dut.w_irq_take), .last_req(last_req),
    .exec_trap(dut.w_exec_trap), .timer_command(dut.w_timer_command),
    .timer_expired(dut.reg_timer_expired), .timer_busy(dut.w_timer_busy),
    .pc(pc), .instr(word_data), .paddr(paddr), .pwdata(pwdata), .prdata(prdata),
    .cause(dut.reg_mcause), .epc(dut.reg_mepc), .irq(irq),
    .pending(dut.reg_irq_pending), .strobes(pstrb), .irq_depth(dut.w_irq_depth),
    .cycle(cycle), .trace_case(dv_trace_case)
);
