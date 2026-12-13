#------------------------------------------------------------------------------
# Synopsys Lint Run Script
#------------------------------------------------------------------------------

# Project inputs
set FILELIST   ../../rtl/filelist.f
set DEFINES    ""
set TOP_DESIGN m_vlsit_mrv_cpu

# Lint setup
set enable_lint true
configure_lint_setup
configure_lint_tag_parameter \
  -tag W123 \
  -parameter HANDLE_LARGE_BUS \
  -value yes \
  -goal lint_rtl_enhanced

# Parse and elaborate
analyze \
  -format sverilog \
  -vcs "-f $FILELIST" \
  -define "$DEFINES -timescale=1ns/10ps +lint=TFIPC-L"
set mode 0
if {[info exists env(CPU_MULTI_CYCLE)]} { set mode $env(CPU_MULTI_CYCLE) }
elaborate $TOP_DESIGN -parameters PARA_MULTI_CYCLE=$mode

# Run checks
check_lint
