# MRV-CPU verification / Kiểm chứng MRV-CPU

The [consolidated DV specification](docs/00_plan/dv_spec.md) describes the environment, coverage contract and current results. The [gate record](docs/00_plan/signoff.md) records approvals.

[Đặc tả DV hợp nhất](docs/00_plan/dv_spec.md) mô tả môi trường, chỉ tiêu và kết quả hiện có. [Hồ sơ duyệt](docs/00_plan/signoff.md) ghi nhận từng cổng review.

## Run / Chạy

From the repo root with Python 3.10+, native Verilator and a C++20 compiler, run in a fresh output directory. The default tool path uses the installed OSS CAD Suite. Override it with `--tool-bin` for another installation.

Chạy từ thư mục gốc repo. Mỗi lần chạy dùng một thư mục đầu ra mới; có thể chỉ định nơi cài công cụ bằng `--tool-bin`.

```powershell
python configurable_cpu/sim/tests/test_isa_model.py
python configurable_cpu/sim/tests/test_oracles.py
python configurable_cpu/sim/scripts/run_coverage_pilot.py --profile S2-B1-R0 --out build/dv-pilot-replay
python configurable_cpu/sim/tests/qualify_pilot_trace.py build/dv-pilot-replay/apb_samples.csv --out build/dv-pilot-replay/projection.json
```

The pilot runs the existing deterministic HDS bench, adds a passive APB pin recorder and records raw Verilator coverage. Its profile has no random seed. The independent Python model is qualified with known answers and predicts the APB commands in T01–T03. The full DUT architectural trace is pending.

Pilot dùng bench HDS có sẵn, ghi mẫu chân APB thụ động và lưu coverage gốc từ Verilator. Bench này dùng chương trình cố định. Mô hình Python đã được đối chiếu với giao dịch APB quan sát được ở T01–T03. Phần đối chiếu toàn bộ luồng thực thi của DUT vẫn đang chờ.

## M2 boot ROM regression

The default regression and `--suite hds` run [the M2 boot ROM test](tests/m2_boot_rom/tb.sv) with combinational BIU fetch. The bench uses the checked-in [image](tests/m2_boot_rom/imem.hex) and the functional ROM model. It checks normal boot, five APB wait cycles before acknowledgement, sticky halt after an APB error, reboot after reset, and a completed read with an invalid acknowledgement. The APB registers model a test peripheral.

Run just this test from the repository root. Add `--waves` to capture `boot_rom.vcd`.

```sh
python scripts/regression.py --suite hds --only m2-boot-rom --out build/m2-boot-test
```

The test loads the checked-in image directly. To regenerate it from [boot.S](tests/m2_boot_rom/boot.S), use GNU RISC-V GCC and binutils with the firmware builder and a fresh output directory.

```sh
python .agents/skills/vlsit-mrv-rom-firmware/scripts/vlsit_mrv_rom_firmware.py build \
  --cpu configurable_cpu --schedule 2 --rom rtl --rom-base 0 --rom-bytes 8192 \
  --reset-vector 0x1000 --trap-vector 0x100 --max-code-bytes 64 \
  --out build/m2-boot-image configurable_cpu/sim/tests/m2_boot_rom/boot.S
git diff --no-index --ignore-cr-at-eol configurable_cpu/sim/tests/m2_boot_rom/imem.hex build/m2-boot-image/imem.hex
```

## Serial campaign / Campaign tuần tự

Use native Verilator with support for `--coverage-branch`. The runner requests separate line and branch counters. It checks the pinned production RTL hash using LF line endings and retains byte-exact hashes of the frozen inputs for replay. The [verification report](docs/verification_report.md) identifies the measured baseline and archived evidence.

From the repository root, use the campaign runner for all 14 legal schedule/route/ROM profiles. It uses one verification job, freezes the source set and retains the pass/fail results separately for each seed. The grader reconciles the architectural events from T02 and T14, the ordered APB responses and the 33 planned functional bins.

Chạy từ thư mục gốc repo. Runner dùng một job, giữ bản chụp nguồn và kết quả theo từng seed. Khi guard tài nguyên dừng, dùng `--resume` với cùng thư mục để giữ nguyên bằng chứng đã pass.

```powershell
python configurable_cpu/sim/scripts/run_coverage_campaign.py --out build/dv-campaign
python configurable_cpu/sim/scripts/grade_coverage_campaign.py build/dv-campaign
python configurable_cpu/sim/scripts/prove_coverage_holes.py --out build/dv-coverage-proofs
python configurable_cpu/sim/scripts/capture_priority_waves.py --campaign build/dv-campaign --out build/dv-priority-waveforms
```

Run these commands sequentially. The raw coverage report keeps all emitted DUT points. A proof can support a proposed exclusion at G5; it does not change the raw score.

## Evidence / Bằng chứng

The run folder retains the source snapshot, exact commands, stage logs, signal sample CSV, APB verdict, coverage database and coverage-point/metric JSON. The monitor-enabled pilot is under `build/dv-coverage-pilot-s2-monitored`. Compare verdicts and normalized metrics across a replay rather than comparing log timestamps.

Thư mục chạy giữ nguồn đã dùng, lệnh, log, mẫu APB, kết quả checker và dữ liệu coverage. Bản pilot có monitor nằm tại `build/dv-coverage-pilot-s2-monitored`. Khi chạy lại, so sánh verdict và số điểm coverage theo metric; timestamp trong log có thể khác nhau.
