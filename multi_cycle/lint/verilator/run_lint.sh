#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export MRV_CPU_HOME="$ROOT_DIR"

cd "$ROOT_DIR"

verilator --lint-only --sv -Wall \
  --top-module m_vlsit_mrv_cpu \
  -f rtl/filelist.f \
  "$@"
