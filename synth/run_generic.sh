#!/usr/bin/env bash
set -euo pipefail

if (( $# > 3 )) || [[ ${1:-0} != [01] || ${2:-1} != [01] || ${3:-0} != [01] ]]; then
    printf 'Usage: bash synth/run_generic.sh [compact_regs=0|1] [bit_imm=0|1] [multi_cycle=0|1]\n' >&2
    exit 2
fi

compact_regs=${1:-0}
bit_imm=${2:-1}
multi_cycle=${3:-0}
cd "$(dirname "${BASH_SOURCE[0]}")/.."
sources=(rtl/*.sv)

"${YOSYS:-yosys}" -Q -m slang -p "
    read_slang --top m_vlsit_mrv_cpu -G PARA_COMPACT_REGS=$compact_regs -G PARA_BIT_IMM=$bit_imm -G PARA_MULTI_CYCLE=$multi_cycle ${sources[*]}
    synth -top m_vlsit_mrv_cpu -flatten -noabc
    abc -g simple
    stat
    ltp -noff
"
