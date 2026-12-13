#------------------------------------------------------------------------------
# Synopsys DC Synthesis Run Script
#------------------------------------------------------------------------------

# Project inputs
set MRV_CPU_HOME  $env(MRV_CPU_HOME)
set FILELIST    ../../rtl/filelist.f
set DEFINES     ""
set TOP_DESIGN  m_vlsit_mrv_cpu
set SDC_PATH    ./sdc.tcl
set MAX_CORES   16
proc bit_parameter {name fallback} {
  if {![info exists ::env($name)]} { return $fallback }
  if {![regexp {^[01]$} $::env($name)]} { error "$name must be 0 or 1" }
  return $::env($name)
}

set multi_cycle [bit_parameter CPU_MULTI_CYCLE 0]
set compact_regs [bit_parameter CPU_COMPACT_REGS 0]
set bit_imm [bit_parameter CPU_BIT_IMM 1]
set profile "m${multi_cycle}_c${compact_regs}_b${bit_imm}"
set OUTPUT_DIR  "output/$profile"
set REPORT_DIR  "report/$profile"

file mkdir $OUTPUT_DIR
file mkdir $REPORT_DIR

# Tool setup
set_host_options -max_core $MAX_CORES

set LIBRARY_DIR "/tools/PDK/GF180/globalfoundries-pdk-libs-gf180mcu_fd_sc_mcu7t5v0/build/synopsys"
set TARGET_LIBRARY_FILE "gf180mcu_fd_sc_mcu7t5v0__ss_n40C_1v62.db"

set search_path  "$LIBRARY_DIR"
if {[info exists env(MRV_TARGET_DB)]} {
  set target_db [file normalize $env(MRV_TARGET_DB)]
  set LIBRARY_DIR [file dirname $target_db]
  set TARGET_LIBRARY_FILE [file tail $target_db]
}
if {![file exists [file join $LIBRARY_DIR $TARGET_LIBRARY_FILE]]} {
  error "Set MRV_TARGET_DB to the target Synopsys .db library file"
}
set link_library "$TARGET_LIBRARY_FILE"

set_app_var search_path       $search_path
set_app_var synthetic_library dw_foundation.sldb
set_app_var target_library    $TARGET_LIBRARY_FILE
set_app_var link_library      "* $TARGET_LIBRARY_FILE $synthetic_library"

# Analyze and elaborate
analyze \
  -format sverilog \
  -vcs "-f $FILELIST" \
  -define "$DEFINES -timescale=1ns/10ps +lint=TFIPC-L"

puts "Elaborate"
set parameters [join [list PARA_MULTI_CYCLE=$multi_cycle PARA_COMPACT_REGS=$compact_regs PARA_BIT_IMM=$bit_imm] ,]
elaborate $TOP_DESIGN -parameters $parameters
current_design $TOP_DESIGN

# Pre-compile checks and constraints
puts "Check Design"
check_design

puts "Uniquify"
uniquify -force

source $SDC_PATH

# Compile
puts "Synthesis"

# Keep hierarchy names
set_ungroup [get_designs *] false
set_app_var compile_ultra_ungroup_dw false
set_boundary_optimization [get_designs $TOP_DESIGN] false

# Compile with less auto-ungroup
compile_ultra -no_autoungroup -gate_clock -scan
# compile -exact_map

# ============================================================================
# Generate Reports
# ============================================================================
puts ""
puts "Generating reports..."

puts "  - Area report..."
report_area -hierarchy > $REPORT_DIR/area.rpt

puts "  - Cell report..."
report_cell > $REPORT_DIR/cell.rpt

puts "  - Timing report..."
report_timing -transition_time -nets -attributes -nosplit -significant_digits 4 > $REPORT_DIR/timing.rpt

puts "  - Power report..."
report_power > $REPORT_DIR/power.rpt

puts "  - Constraints report..."
report_constraint -all_violators > $REPORT_DIR/constraints.rpt

puts "  - QoR summary..."
report_qor > $REPORT_DIR/qor.rpt

# ============================================================================
# Save Output Files
# ============================================================================
puts ""
puts "Writing output files..."

write_file -format ddc -hierarchy -output $OUTPUT_DIR/${TOP_DESIGN}.ddc
puts "  - $OUTPUT_DIR/${TOP_DESIGN}.ddc"

write -format verilog -hierarchy -output $OUTPUT_DIR/${TOP_DESIGN}_syn.v
puts "  - $OUTPUT_DIR/${TOP_DESIGN}_syn.v"

write_sdf -version 3.0 $OUTPUT_DIR/${TOP_DESIGN}.sdf
puts "  - $OUTPUT_DIR/${TOP_DESIGN}.sdf"

puts ""
puts "Synthesis complete!"
puts ""
puts "Output files in $OUTPUT_DIR/:"
puts "  - ${TOP_DESIGN}.ddc      (Design database)"
puts "  - ${TOP_DESIGN}_syn.v    (Gate-level netlist)"
puts "  - ${TOP_DESIGN}.sdf      (Timing delays)"
puts ""
puts "Reports in $REPORT_DIR/:"
puts "  - area.rpt         (Area summary)"
puts "  - cell.rpt         (Cell list)"
puts "  - timing.rpt       (Timing analysis)"
puts "  - power.rpt        (Power analysis)"
puts "  - constraints.rpt  (Constraint violations)"
puts "  - qor.rpt          (QoR summary)"

# Clean up temporary files
puts ""
puts "Cleaning up..."
file delete -force alib-52
file delete -force cksum_dir
file delete -force default.svf
foreach file [glob -nocomplain *.pvl] {
    file delete $file
}
foreach file [glob -nocomplain *.syn *.mr] {
    file delete $file
}
puts "  - Removed temporary files"

exit
