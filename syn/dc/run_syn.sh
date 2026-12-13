#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
export MRV_CPU_HOME="$(cd ../.. && pwd)"
dc_shell -f run_syn.tcl
