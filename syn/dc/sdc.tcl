set clk_freq_mhz      10.0
if {[info exists env(MRV_CLK_FREQ_MHZ)]} {
    set clk_freq_mhz $env(MRV_CLK_FREQ_MHZ)
}
set clk_margin_ratio  [expr {1.0/6.0}]
set io_delay_ratio    0.3

set clk_period_ns [expr {(1000.0 / $clk_freq_mhz) * (1.0 - $clk_margin_ratio)}]
set io_delay_ns   [expr {$clk_period_ns * $io_delay_ratio}]

create_clock -name i_clk -period $clk_period_ns [get_ports i_clk]

set_input_delay $io_delay_ns -clock [get_clocks i_clk] [remove_from_collection [all_inputs] [get_ports {i_clk i_interrupt}]]
set_output_delay $io_delay_ns -clock [get_clocks i_clk] [all_outputs]

# Treat the external interrupt as asynchronous to `i_clk`.
# Only the first synchronizer stage is exempted from timing so the
# remaining synchronizer chain stays fully timed.
set_false_path -from [get_ports i_interrupt]
