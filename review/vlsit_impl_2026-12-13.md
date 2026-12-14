# Implementation review — MRV-CPU / Đánh giá triển khai — MRV-CPU

| Field / Trường | Value / Giá trị |
|---|---|
| IP | `m_vlsit_mrv_cpu` |
| Specification | `docs/MRV-CPU-SPEC.md` (no revision identifier) |
| Review date | 2026-12-13 |
| Overall verdict | Not ready (weighted 1.49/5) |
| Review scope | RTL, spec, diagrams, test sources, lint/simulation/synthesis evidence inventory |

## 1. Summary / Executive summary / Tóm tắt điều hành

**EN.** MRV-CPU is a small 32-bit single-cycle RV32I-subset core with a blocking APB3 data-memory interface and one edge-triggered interrupt. The RTL modules, specification, diagrams and three simulation source programs were reviewed statically. Four major implementation mismatches were found: interrupt loss during BIU stall, missing JALR target alignment, register writes during stall, and asynchronous RTL reset against a synchronous-reset specification. Testbench failure propagation and missing top-level interface/implementation evidence also need action. The scorecard computes a weighted score of 1.49 and verdict **Not ready**, so the core is not ready for integration sign-off. The highest-priority changes are to define and fix interrupt/stall arbitration, clear JALR target bits, and align the reset/write-enable contract; then run the approved verification plan.

**VI.** MRV-CPU là CPU 32-bit nhỏ, datapath single-cycle với tập con RV32I, giao tiếp APB3 kiểu blocking cho data memory và một interrupt phát hiện cạnh. Review đã đọc tĩnh RTL, specification, sơ đồ và ba chương trình testbench. Có bốn sai khác triển khai mức Major: mất interrupt khi BIU stall, thiếu căn chỉnh địa chỉ JALR, vẫn ghi register khi stall và RTL reset bất đồng bộ trong khi specification yêu cầu reset đồng bộ. Testbench chưa truyền lỗi thành mã thoát khác không; bảng giao diện top-level và bằng chứng triển khai cũng còn thiếu. Scorecard tính điểm có trọng số 1.49 và kết luận **Not ready**, vì vậy chưa sẵn sàng sign-off tích hợp. Ưu tiên xử lý arbitration interrupt/stall, xóa hai bit thấp của JALR và thống nhất reset/write-enable; sau đó chạy kế hoạch verification đã được duyệt.

### Top findings / Phát hiện chính

| ID | Severity | Label | Area | Finding | Locator |
|---|---|---|---|---|---|
| F-001 | Major | FACT | functions | Interrupt edge is lost during BIU stall | §Interrupt Logic; rtl/m_vlsit_mrv_cpu_ctrl.sv:58 |
| F-002 | Major | FACT | functions | JALR target low bits are not cleared | §Supported Instructions; rtl/m_vlsit_mrv_cpu.sv:83-85 |
| F-003 | Major | FACT | functions | Register writes are not disabled during stall | §Stall Logic; rtl/m_vlsit_mrv_cpu_ctrl.sv:64 |
| F-004 | Major | FACT | clock_reset_cdc | RTL reset is asynchronous against synchronous-reset spec | §Architecture; rtl/m_vlsit_mrv_cpu.sv:65,95 |
| F-005 | Minor | FACT | verification_quality | Testbench failure does not force a nonzero exit | sim/tests/instructions_test/tb.sv line 280-295 |
| F-006 | Minor | FACT | interfaces | CPU top-level ports and parameters are undocumented | §Hardware Components; rtl/m_vlsit_mrv_cpu.sv:10-33 |
| F-007 | Observation | FACT | asic_feasibility | Synthesis, SDC and implementation evidence are absent | README.md; review/artifacts.json line 1 |

| Review metric | Result |
|---|---|
| Review items | 18 |
| Items with issues | 7 |
| Potential bugs | 4 |
| Findings | 7 |
| Critical | 0 |
| High | 4 |
| Medium | 2 |
| Low | 1 |
| Waivable | 0 |
| Fixable | 7 |
| Engineer confirmed | 0 |
| Pending confirmation | 11 |

| Gate metric | Result |
|---|---|
| Gate script result | `PASS`; 11 findings |
| Waiver usage | 0/10 |
| Unwaived Critical | 0 |
| Deterministic audit sample | 2/11 traced (18%) |
| Engineer decision status | 11 pending |
| Implemented fixes | 0; verdicts are reviewer proposals |

## 2. Scorecard / Bảng điểm

**EN.** The weighted score and Ready/Conditional/Not ready verdict are calculated by the review-kit scorecard script. A score of 0 means the area is absent from the specification; a score of 1 means evidence is absent.

**VI.** Điểm có trọng số và kết luận Ready/Conditional/Not ready được tính bằng script scorecard của bộ review. Điểm 0 nghĩa là specification không đề cập lĩnh vực; điểm 1 nghĩa là thiếu bằng chứng.

| Area | Weight | Score | Justification |
|---|---:|---:|---|
| application_fit | 1.0 | 2 | The repository identifies a mini RV32I CPU but names no SoC, workload, deployment constraints or acceptance target. The available behavior is suited to a learning/reference core; commercial product fit is not established. |
| features | 1.0 | 2 | Thirteen instructions and one edge-triggered interrupt are described. Exception handling, byte/halfword accesses, debug, performance counters and optional configurations are absent or explicitly outside this subset. |
| functions | 1.5 | 2 | The ALU, immediate generator, register file, control logic and APB FSM are present. Stall priority, write-enable behavior and JALR alignment do not match the written behavior contract. |
| interfaces | 1.5 | 2 | The APB signals are described, but the CPU top-level port and parameter contract is absent. The static port cross-check therefore finds 12 undocumented RTL ports rather than a meaningful name-by-name comparison. |
| clock_reset_cdc | 1.5 | 2 | One clock is used and the external interrupt passes through two synchronizer stages plus an edge-history flop. The written synchronous-reset contract conflicts with asynchronous reset flops, and reset release is not visibly synchronized. |
| parameters | 1.0 | 2 | Reset and interrupt vector parameters have defaults in RTL, but the specification gives no parameter table, allowed ranges, alignment checks or override behavior. |
| data_representation | 0.5 | 3 | The datapath and memory words are 32-bit and the instruction formats are represented. Word alignment is a stated contract, but JALR target low bits are not cleared as specified. |
| asic_feasibility | 1.5 | 1 | The RTL is structurally synthesizable by inspection, but no synthesis script, technology library, mapped result or implementation report is present. A structural storage proxy is listed in the report. |
| sdc_timing | 1.5 | 1 | No SDC, clock target, input/output delay assumptions or timing report is present; timing closure cannot be assessed. |
| area_power | 1.0 | 1 | No mapped area or power evidence exists. The 1,160-bit state estimate is a structural proxy only and excludes cells, buffering, memory mapping and physical overhead. |
| performance | 1.5 | 2 | The specification calls the datapath single-cycle but gives no frequency, CPI or throughput target. APB loads/stores add setup/access/wait/done phases and depend on PREADY. |
| software_ease | 1.0 | 2 | The instruction subset and sample assembly/C programs are understandable, but there is no defined ABI, exception model, device map, interrupt prologue convention or compatibility claim. |
| dft | 1.0 | 0 | DFT is not addressed in the specification or repository evidence. |
| security_ras | 1.0 | 0 | Security, fault response, parity/ECC, exception containment and RAS behavior are not addressed. |
| verification_quality | 1.5 | 1 | Three simulation programs and testbenches are present, but there are no result logs, formal properties, coverage reports or requirement IDs. Testbench failures print text and still call $finish. |
| documentation | 0.5 | 1 | The specification has useful tables and diagrams but no formal requirement IDs, top-level interface table, verification mapping or explicit open items. The repository README claims synthesis flow without corresponding synthesis files. |
| integration_effort | 1.0 | 2 | An integrator can infer the basic APB transfer and external instruction-memory connection, but must resolve reset, interrupt-during-stall, vector parameter, memory map and absent APB error handling details. |
| market_position | 1.0 | 1 | No market or product target is stated. Against commercial embedded CPUs, the 13-instruction subset has no published performance, area, power, software compatibility, debug or safety evidence; the comparison is therefore a class-level gap assessment, not an apples-to-apples benchmark. |
| **Weighted** | **20.5** | **1.49** | **Verdict: Not ready** |

The lowest-scoring areas are DFT and security/RAS, which are not specified, followed by ASIC feasibility, SDC timing and area/power, where no implementation reports exist. The 1,160-bit state count below is a structural proxy, not mapped area.

## 3. Application fit / Phù hợp ứng dụng

**EN.** The README describes a mini CPU project, but the specification does not state a deployment, workload, neighboring SoC blocks or acceptance limits. Treat the design as an educational/reference core until a use case is defined.

**VI.** README mô tả đây là dự án CPU mini nhưng specification chưa nêu ứng dụng, workload, các block SoC lân cận hay giới hạn chấp nhận. Nên xem đây là core học tập/tham khảo cho đến khi xác định use case.

## 4. Features / Tính năng

**EN.** The implemented feature scope is a small instruction subset, 32 registers, word loads/stores and one edge interrupt. The surrounding feature limits—exceptions, byte/halfword operations, debug and protection—are not productized.

**VI.** Phạm vi tính năng gồm tập lệnh nhỏ, 32 register, load/store word và một interrupt cạnh. Các giới hạn về exception, byte/halfword, debug và protection chưa được hoàn thiện thành sản phẩm.

## 5. Functions and cycle behavior / Chức năng và hành vi theo chu kỳ

**EN.** The datapath modules correspond to the documented instruction classes, but the stall/interrupt arbitration, stall write enable and JALR target mask are implementation mismatches. Per-instruction source tests exist but were not run.

**VI.** Các module datapath tương ứng nhóm lệnh trong tài liệu, nhưng arbitration stall/interrupt, write enable khi stall và mask địa chỉ JALR không khớp. Có source test theo lệnh nhưng chưa chạy.

## 6. Interfaces and protocol / Giao diện và giao thức

**EN.** Component-level APB and IMEM connections are documented, while the actual 12-port CPU top and two parameters have no matching interface table. APB error, timeout and interrupt-during-transaction contracts also need definition.

**VI.** Giao tiếp APB và IMEM ở mức component đã được mô tả, nhưng CPU top có 12 port và hai parameter chưa có bảng giao diện tương ứng. Cần định nghĩa thêm error/timeout APB và interrupt khi transaction đang chạy.

## 7. Clock, reset and CDC / Clock, reset và CDC

**EN.** The interrupt input has a two-stage synchronizer and edge-history bit on the core clock. Reset is asynchronous in RTL, conflicts with the synchronous contract, and has no visible synchronized release or RDC report.

**VI.** Interrupt đầu vào đi qua synchronizer hai tầng và bit lưu cạnh theo clock core. Reset RTL bất đồng bộ, trái hợp đồng reset đồng bộ, chưa thấy đồng bộ hóa khi nhả reset hoặc báo cáo RDC.

## 8. Parameters / Tham số

**EN.** PARA_RESET_VECTOR is 32 bits and PARA_INT_VECTOR is 12 bits in RTL. The specification gives defaults in prose but no legal range, alignment requirement, override test or statement that the interrupt vector is treated as a signed I-immediate.

**VI.** RTL khai báo PARA_RESET_VECTOR 32-bit và PARA_INT_VECTOR 12-bit. Specification nêu giá trị mặc định trong prose nhưng thiếu miền hợp lệ, căn chỉnh, test override và mô tả vector interrupt được xử lý như I-immediate có dấu.

## 9. Data representation / Biểu diễn dữ liệu

**EN.** Datapath and word memory data are 32 bits; immediate formats and little-endian are named. JALR does not implement the stated low-two-bit clearing, while unaligned data accesses are explicitly undefined.

**VI.** Datapath và word data memory có 32-bit; các format immediate và little-endian được nêu. JALR chưa xóa hai bit thấp theo mô tả; unaligned data access được specification để undefined.

## 10. ASIC feasibility / Khả thi ASIC

**EN.** Structural estimate: 32×32 register-file bits (1,024) + PC (32) + interrupt synchronizer/history (3) + BIU address/write-data/control (65) + BIU read-data (32) + BIU state and registered APB handshake (4) = approximately 1,160 state bits. This is a count proxy only; reset style, cell mapping, clock tree, memory inference and target frequency remain unassessed.

**VI.** Ước lượng cấu trúc: register file 32×32 (1.024 bit) + PC (32) + synchronizer/history interrupt (3) + address/write-data/control BIU (65) + read-data BIU (32) + state BIU và handshake APB đã register (4) = khoảng 1.160 bit trạng thái. Đây chỉ là proxy đếm bit; reset, ánh xạ cell, clock tree, memory inference và tần số mục tiêu chưa được đánh giá.

## 11. SDC and timing / SDC và timing

**EN.** No clock period, uncertainty, I/O delays, false/multicycle paths, exception policy or SDC file is checked in. PADDR/PWDATA/PWRITE and PRDATA are registered by design, but that alone is not timing closure evidence.

**VI.** Không có clock period, uncertainty, I/O delay, false/multicycle path, policy exception hay file SDC. PADDR/PWDATA/PWRITE và PRDATA được register, nhưng điều đó chưa chứng minh timing closure.

## 12. Area and power / Diện tích và công suất

**EN.** No mapped netlist, target library, PVT corner, synthesis estimate or power stimulus/report is present. The state-bit proxy is not an area or power estimate in physical units.

**VI.** Không có netlist mapped, thư viện đích, corner PVT, ước lượng synthesis hay stimulus/báo cáo power. Proxy số bit trạng thái không phải ước lượng diện tích hoặc công suất theo đơn vị vật lý.

## 13. Performance and throughput / Hiệu năng và thông lượng

**EN.** Non-memory instructions use a single-cycle combinational path by architecture description. Loads/stores wait through BIU SETUP and ACCESS, then depend on PREADY; no maximum wait, clock target, CPI, interrupt latency or throughput is quantified.

**VI.** Lệnh không truy cập memory theo mô tả dùng datapath một chu kỳ. Load/store phải qua SETUP và ACCESS của BIU, phụ thuộc PREADY; chưa định lượng thời gian chờ tối đa, clock, CPI, độ trễ interrupt hay throughput.

## 14. Software and application ease / Dễ lập trình và ứng dụng

**EN.** The repository includes a whitelist-based image builder and sample assembly/C programs. It does not define an ABI/application profile, startup/exception flow, memory map, driver contract or compatibility with a general RV32I toolchain.

**VI.** Repository có image builder giới hạn mnemonic và chương trình mẫu Assembly/C. Chưa định nghĩa ABI/profile ứng dụng, startup/exception flow, memory map, driver contract hay khả năng tương thích toolchain RV32I chung.

## 15. DFT / DFT

**EN.** There is no scan, test mode, test clock, memory test, ATPG or DFT exclusion statement in the reviewed materials.

**VI.** Tài liệu chưa có scan, test mode, test clock, memory test, ATPG hoặc tuyên bố loại trừ DFT.

## 16. Security and RAS / An toàn và độ tin cậy

**EN.** No privilege model, protection boundary, fault detection, ECC/parity, watchdog interaction or recovery behavior is defined. The single interrupt is not a security or RAS mechanism by itself.

**VI.** Chưa định nghĩa privilege model, ranh giới bảo vệ, phát hiện lỗi, ECC/parity, watchdog interaction hay phục hồi. Một interrupt đơn lẻ không tự tạo thành cơ chế security hoặc RAS.

## 17. Verification quality / Chất lượng kiểm chứng

**EN.** Three testbenches cover instruction programs, Fibonacci and data-memory sorting, and an APB BFM exposes a wait-state parameter. Current tests use zero waits; no simulation/lint/formal/coverage result is present, and $finish is unconditional after failures.

**VI.** Ba testbench bao phủ chương trình lệnh, Fibonacci và sort data memory; APB BFM có parameter wait state. Test hiện dùng 0 wait; không có kết quả simulation/lint/formal/coverage, và $finish vẫn chạy dù test lỗi.

## 18. Documentation and traceability / Tài liệu và truy vết

**EN.** The specification has architecture tables and diagrams, but inventory found zero formal requirement IDs, zero tests/properties named in the specification, no open-item IDs and no top-level module table. Reviewer IDs are used in matrix.csv for traceability.

**VI.** Specification có bảng kiến trúc và sơ đồ, nhưng inventory tìm thấy 0 requirement ID chính thức, 0 test/property được gọi tên, không có mã open item và thiếu bảng module top-level. matrix.csv dùng ID do reviewer gán để truy vết.

## 19. Integration effort and bring-up / Công sức tích hợp và bring-up

**EN.** An SoC integrator must supply instruction memory and an APB slave and decide address map, reset release, vector legality, APB error response, timeout policy, and precise interrupt behavior while a transfer is active.

**VI.** Người tích hợp SoC phải cung cấp instruction memory và APB slave, đồng thời quyết định address map, nhả reset, vector hợp lệ, APB error, timeout và hành vi interrupt chính xác khi transaction đang chạy.

## 20. Market position / Vị thế thị trường

**EN.** The relevant class is a compact embedded CPU. As of 2026-12-13, Arm describes Cortex-M0+ as a 32-bit, two-stage embedded processor with NVIC and optional MPU/debug features; Andes describes N22 as a 32-bit two-stage RISC-V core with broader ISA, interrupt, bus and debug options. SiFive announced its E2 MCU-core family in 2018. MRV-CPU has no published PPA, compatibility or target-market evidence, so it cannot be compared quantitatively.

| Expectation | MRV-CPU | Arm Cortex-M0+ | Andes N22 | SiFive E2 | Assessment |
|---|---|---|---|---|---|
| Embedded 32-bit CPU scope | 13-instruction RV32I subset; one interrupt; no PPA/compatibility target | Armv6-M, 2-stage, NVIC; optional MPU/debug and peripherals ([Arm product support, accessed 2026-12-13](https://support.arm.com/compute-ip/cortex-m0-plus)) | 32-bit, 2-stage RISC-V; broader ISA and interrupt/bus/debug options ([Andes N22, accessed 2026-12-13](https://www.andestech.com/en/products-solutions/andescore-processors/riscv-n22/)) | Commercial low-power MCU core family for embedded use ([SiFive E2 announcement, 2018-06-25](https://www.sifive.com/press/sifive-unveils-smallest-lowest-power-risc-v-designs)) | MRV-CPU is materially less specified; no direct PPA comparison is justified. |

Sources are vendor primary pages/releases; access date 2026-12-13. The review uses feature descriptions only and makes no unsupported competitor numeric claim.

**VI.** Nhóm tham chiếu là CPU nhúng nhỏ gọn. Tính đến 2026-12-13, Arm mô tả Cortex-M0+ là processor nhúng 32-bit, hai stage với NVIC và tùy chọn MPU/debug; Andes mô tả N22 là core RISC-V 32-bit hai stage với ISA, interrupt, bus và debug options rộng hơn. SiFive công bố dòng core MCU E2 năm 2018. MRV-CPU chưa có PPA, tương thích hay thị trường mục tiêu được công bố nên không thể so sánh định lượng.

**Nguồn thị trường:** các trang vendor chính thức nêu trong bảng phía trên; ngày truy cập 2026-12-13. Review chỉ so sánh mô tả tính năng, không suy diễn số liệu PPA.

## 21. Actions / Hành động

**EN.** P0: define and fix interrupt arbitration during BIU stall (F-001); mask JALR target low bits (F-002); gate RegWEn during stall (F-003); make reset behavior match the chosen contract (F-004). P1: make testbench failure fatal (F-005) and document all top-level ports/parameters (F-006). P2: add or correct the synthesis/SDC evidence claim (F-007). No RTL or specification files were changed in this review.

**VI.** P0: định nghĩa và sửa arbitration interrupt khi BIU stall (F-001); mask hai bit thấp của JALR (F-002); khóa RegWEn khi stall (F-003); thống nhất reset với hợp đồng đã chọn (F-004). P1: cho testbench kết thúc lỗi bằng mã khác không (F-005) và tài liệu hóa port/parameter top-level (F-006). P2: bổ sung hoặc sửa tuyên bố về bằng chứng synthesis/SDC (F-007). Review không sửa RTL hoặc specification.

## 22. Evidence appendix / Phụ lục bằng chứng

**EN.** The evidence set covers the specification, RTL, testbench sources and project configuration. The static port comparison found 12 top-level RTL ports but no matching top-level interface table in the specification; there is no comparable parameter table. The repository contains no lint, CDC, RDC, SDC, synthesis or implementation result reports. README describes a synthesis flow, so implementation claims remain unverified. Structural checks are static evidence and do not replace simulation or formal verification.

**VI.** Tập bằng chứng bao gồm đặc tả, RTL, mã testbench và cấu hình dự án. Đối chiếu cổng tĩnh tìm thấy 12 cổng ở mô-đun top của RTL nhưng đặc tả không có bảng giao diện top tương ứng; cũng không có bảng tham số để đối chiếu. Kho mã không có báo cáo kết quả lint, CDC, RDC, SDC, tổng hợp hoặc triển khai. README mô tả luồng tổng hợp nên các tuyên bố triển khai chưa được xác minh. Kiểm tra cấu trúc chỉ là bằng chứng tĩnh, không thay thế mô phỏng hoặc kiểm chứng hình thức.

| requirement | rql_module | rtl_location | test_or_property | status | comment |
| --- | --- | --- | --- | --- | --- |
| REQ-ARCH-01 | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69 | RI-06; sim/tests/instructions_test/tb.sv (source only) | not verified | F-007: no result artifact/run evidence. |
| REQ-ARCH-02 | m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu.sv:10-61 | RI-01; STATIC-RI-01 | match | 32-bit datapath declarations. |
| REQ-ARCH-03 | m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu.sv:10-33 | RI-17; STATIC-RI-17 | match | Top-level address/data ports are 32-bit. |
| REQ-ARCH-04 | m_vlsit_mrv_cpu_regfile | rtl/m_vlsit_mrv_cpu_regfile.sv:22-35 | RI-03; STATIC-RI-03 | match | 32 entries of 32 bits. |
| REQ-ARCH-05 | m_vlsit_mrv_cpu; sim/lib/imem | rtl/m_vlsit_mrv_cpu.sv:22-23; sim/lib/imem.sv:1-30 | RI-02; STATIC-RI-02 | match | Instruction and data paths are separate. |
| REQ-ARCH-06 | m_vlsit_mrv_cpu_biu; apb_slave_bfm | rtl/m_vlsit_mrv_cpu_biu.sv:16-30; sim/lib/apb_slave_bfm.sv:1-80 | RI-08; RI-09 | not verified | Word-only access leaves byte-order behavior untested.; F-007: no result artifact/run evidence. |
| REQ-ARCH-07 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_biu;m_vlsit_mrv_cpu_regfile | rtl/m_vlsit_mrv_cpu.sv:15; rtl/m_vlsit_mrv_cpu_biu.sv:12; rtl/m_vlsit_mrv_cpu_regfile.sv:11 | RI-01; STATIC-RI-01 | match | All state uses the single i_clk input. |
| REQ-ARCH-08 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_biu;m_vlsit_mrv_cpu_regfile | rtl/m_vlsit_mrv_cpu.sv:65-75,95-100; rtl/m_vlsit_mrv_cpu_biu.sv:44-54; rtl/m_vlsit_mrv_cpu_regfile.sv:24-32 | RI-01; RI-17 | mismatch | F-004: RTL uses asynchronous assertion; spec says synchronous. |
| REQ-IMEM-01 | m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu.sv:22,92 | RI-02; STATIC-RI-02 | match |  |
| REQ-IMEM-02 | imem;m_vlsit_mrv_cpu | sim/lib/imem.sv:1-30; rtl/m_vlsit_mrv_cpu.sv:23,93 | RI-02; sim/tests/instructions_test/tb.sv (source only) | not verified | IMEM contents and combinational read are not exercised by a run result.; F-007: no result artifact/run evidence. |
| REQ-BIU-01 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu.sv:150-166; rtl/m_vlsit_mrv_cpu_biu.sv:16-21 | RI-08; RI-09 | match |  |
| REQ-BIU-02 | m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:23-30,102-125 | RI-15; STATIC-RI-15 | match | Registered command outputs are implemented. |
| REQ-BIU-03 | m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:50-78,80-100 | RI-15; sim/lib/apb_slave_bfm.sv (source only) | not verified | Handshake sequence is structurally consistent; no run log.; F-007: no result artifact/run evidence. |
| REQ-BIU-04 | m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:80-85 | RI-15; STATIC-RI-15 | match |  |
| REQ-BIU-05 | m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:86-88 | RI-15; STATIC-RI-15 | match |  |
| REQ-BIU-06 | m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:89-92 | RI-15; sim/lib/apb_slave_bfm.sv:46-48 | not verified | Wait-state source support exists; current tests use zero waits.; F-007: no result artifact/run evidence. |
| REQ-BIU-07 | m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:93-99,127-145 | RI-15; STATIC-RI-15 | match |  |
| REQ-BIU-08 | m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:147-152 | RI-08; sim/tests/sort_dmem/tb.sv (source only) | not verified | No runtime read capture evidence.; F-007: no result artifact/run evidence. |
| REQ-BIU-09 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:127-145; rtl/m_vlsit_mrv_cpu.sv:81-85 | RI-02; RI-15 | match | PC hold is selected during stall. |
| REQ-BIU-10 | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_regfile | rtl/m_vlsit_mrv_cpu_ctrl.sv:64; rtl/m_vlsit_mrv_cpu_regfile.sv:24-30 | RI-03; RI-08 | mismatch | F-003: RegWEn is not qualified by BIU stall. |
| REQ-PC-01 | m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu.sv:79-85,95-100 | RI-02; STATIC-RI-02 | match |  |
| REQ-PC-02 | m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu.sv:11,95-100 | RI-01; RI-02; sim/tests/instructions_test/tb.sv:186-188 | not verified | Default reset vector is 0x1000; the bench check was not run.; F-007: no result artifact/run evidence. |
| REQ-REG-01 | m_vlsit_mrv_cpu_regfile | rtl/m_vlsit_mrv_cpu_regfile.sv:22-32 | RI-03; STATIC-RI-03 | match |  |
| REQ-REG-02 | m_vlsit_mrv_cpu_regfile | rtl/m_vlsit_mrv_cpu_regfile.sv:11-19,34-35 | RI-03; STATIC-RI-03 | match |  |
| REQ-REG-03 | m_vlsit_mrv_cpu_regfile | rtl/m_vlsit_mrv_cpu_regfile.sv:28-35 | RI-03; sim/tests/instructions_test/tb.sv (source only) | not verified | Write protection and x0 read source are present, but no result log.; F-007: no result artifact/run evidence. |
| REQ-ALU-01 | m_vlsit_mrv_cpu_alu | rtl/m_vlsit_mrv_cpu_alu.sv:22-35 | RI-04; sim/tests/instructions_test/tb.sv (source only) | not verified | F-007: no result artifact/run evidence. |
| REQ-ALU-02 | m_vlsit_mrv_cpu_alu | rtl/m_vlsit_mrv_cpu_alu.sv:25-35 | RI-04; sim/tests/instructions_test/tb.sv (source only) | not verified | F-007: no result artifact/run evidence. |
| REQ-ALU-03 | m_vlsit_mrv_cpu_alu | rtl/m_vlsit_mrv_cpu_alu.sv:28-35 | RI-13; STATIC-RI-13 | match | Pass-B operation is present. |
| REQ-IMM-01 | m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_immgen.sv:18 | RI-05; STATIC-RI-05 | match |  |
| REQ-IMM-02 | m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_immgen.sv:19 | RI-05; STATIC-RI-05 | match |  |
| REQ-IMM-03 | m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_immgen.sv:20 | RI-05; STATIC-RI-05 | match |  |
| REQ-IMM-04 | m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_immgen.sv:21 | RI-05; STATIC-RI-05 | match |  |
| REQ-IMM-05 | m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_immgen.sv:22 | RI-05; STATIC-RI-05 | match |  |
| REQ-BR-01 | m_vlsit_mrv_cpu_brcomp;m_vlsit_mrv_cpu_ctrl | rtl/m_vlsit_mrv_cpu_brcomp.sv:16; rtl/m_vlsit_mrv_cpu_ctrl.sv:56 | RI-04; RI-12; sim/tests/instructions_test/tb.sv (source only) | not verified | F-007: no result artifact/run evidence. |
| REQ-INT-01 | m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu.sv:63-75 | RI-14; sim/tests/instructions_test/tb.sv:251-268 | not verified | Two-stage synchronizer plus edge history; no result log.; F-007: no result artifact/run evidence. |
| REQ-INT-02 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_ctrl | rtl/m_vlsit_mrv_cpu.sv:12,77-93; rtl/m_vlsit_mrv_cpu_ctrl.sv:58,65 | RI-14 | mismatch | F-001: a BIU stall suppresses the one-cycle edge redirect. |
| REQ-INT-03 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_regfile | rtl/m_vlsit_mrv_cpu.sv:87-90,93,103-112; rtl/m_vlsit_mrv_cpu_ctrl.sv:64-65 | RI-14 | not verified | Isolated interrupt source test exists; interrupt under stall is not covered.; F-007: no result artifact/run evidence. |
| REQ-INT-04 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_ctrl | rtl/m_vlsit_mrv_cpu.sv:81-85; rtl/m_vlsit_mrv_cpu_ctrl.sv:58 | RI-14 | mismatch | F-001: stall hold takes precedence over interrupt jump. |
| REQ-CTRL-01 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_ctrl | rtl/m_vlsit_mrv_cpu.sv:87-90; rtl/m_vlsit_mrv_cpu_ctrl.sv:65 | RI-06; RI-10; RI-11; RI-14 | not verified | The WBSel paths are structurally present; no executed control-flow result.; F-007: no result artifact/run evidence. |
| REQ-ISA-ADD | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-06; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-SUB | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-06; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-AND | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-06; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-OR | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-06; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-ADDI | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-07; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-ANDI | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-07; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-ORI | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-07; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-LW | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_ctrl.sv:49,54,62-65; rtl/m_vlsit_mrv_cpu_biu.sv:80-152 | RI-08; sim/tests/sort_dmem/tb.sv (source only) | not verified | No run log; see F-001/F-003 for stall interactions.; F-007: no result artifact/run evidence. |
| REQ-ISA-SW | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_ctrl.sv:49,54,62-65; rtl/m_vlsit_mrv_cpu_biu.sv:80-152 | RI-09; sim/tests/sort_dmem/tb.sv (source only) | not verified | No run log; see F-001/F-003 for stall interactions.; F-007: no result artifact/run evidence. |
| REQ-ISA-JAL | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-10; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-JALR | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_immgen;m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu_ctrl.sv:53,58,65; rtl/m_vlsit_mrv_cpu.sv:77-89 | RI-11; sim/tests/instructions_test/tb.sv:246-249 | mismatch | F-002: target low bits are not cleared. |
| REQ-ISA-BEQ | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-12; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ISA-LUI | m_vlsit_mrv_cpu_ctrl;m_vlsit_mrv_cpu_alu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35; rtl/m_vlsit_mrv_cpu_immgen.sv:16-24 | RI-13; sim/tests/instructions_test/tb.sv (source only) | not verified | Directed source checks exist but were not run.; F-007: no result artifact/run evidence. |
| REQ-ADDR-01 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu.sv:83-85; rtl/m_vlsit_mrv_cpu_biu.sv:102-125 | RI-16; STATIC-RI-16 | not verified | Aligned word accesses are described; unaligned behavior is expressly undefined.; F-007: no result artifact/run evidence. |
| REQ-ILLEGAL-01 | m_vlsit_mrv_cpu_ctrl | rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69 | RI-16; STATIC-RI-16 | match | No trap is required because the specification says illegal behavior is undefined. |
| REQ-PARAM-01 | m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu.sv:11,95-100 | RI-17; STATIC-RI-17 | not specified | The RTL default is present, but no legal range/override contract is in the spec; F-006. |
| REQ-PARAM-02 | m_vlsit_mrv_cpu;m_vlsit_mrv_cpu_immgen | rtl/m_vlsit_mrv_cpu.sv:12,93; rtl/m_vlsit_mrv_cpu_immgen.sv:18 | RI-17; STATIC-RI-17 | not specified | The 12-bit vector is used as a sign-extended I-immediate; allowable range and alignment are undocumented; F-006. |
| GAP-TOP-IF-01 | m_vlsit_mrv_cpu | rtl/m_vlsit_mrv_cpu.sv:10-33 | RI-17; vlsit_crosscheck.py static result | not specified | Specification contains no CPU top-level port table; F-006. This is a reviewer-added gap row, not a formal spec REQ. |
| GAP-APB-ERR-01 | m_vlsit_mrv_cpu_biu | rtl/m_vlsit_mrv_cpu_biu.sv:23-30,80-152 | RI-16; STATIC-RI-16 | not specified | No PSLVERR/timeout port or mapping is specified; integration must define whether errors are out of scope.; F-006: integration contract is undocumented. |

## 2. Review items / Các mục review

**EN.** Each RI below maps to one or more matrix rows and was checked against the referenced RTL. Results are static-analysis judgments; no design verification command was run.

**VI.** Mỗi RI dưới đây liên kết với một hoặc nhiều dòng matrix và được đối chiếu với RTL. Kết quả là đánh giá tĩnh; không chạy lệnh verification thiết kế.

| Item | Title | Result | Related |
|---|---|---|---|
| RI-01 | Architecture, widths and reset contract | issue | F-004 |
| RI-02 | Instruction memory connection and PC output | pass | none |
| RI-03 | Register file, x0 and stall writes | issue | F-003, PB-03 |
| RI-04 | ALU and branch comparator | pass | none |
| RI-05 | I/S/B/U/J immediate generation | pass | none |
| RI-06 | R-type ADD/SUB/AND/OR | not-assessable | none |
| RI-07 | I-type ADDI/ANDI/ORI | not-assessable | none |
| RI-08 | LW and APB read completion | issue | F-001, F-003, PB-01, PB-03 |
| RI-09 | SW and APB write completion | not-assessable | F-001 |
| RI-10 | JAL link and target | not-assessable | none |
| RI-11 | JALR target alignment and link | issue | F-002, PB-02 |
| RI-12 | BEQ taken and not-taken flow | not-assessable | none |
| RI-13 | LUI upper-immediate behavior | not-assessable | none |
| RI-14 | Interrupt synchronization, edge and priority | issue | F-001, PB-01, F-004, PB-04 |
| RI-15 | BIU APB FSM and registered handshake | pass | none |
| RI-16 | Illegal instructions, unaligned data and error paths | not-assessable | none |
| RI-17 | Top-level ports, parameters and implementation target | issue | F-006, F-007 |
| RI-18 | Verification sources, results and test exit status | issue | F-005, F-007 |

### RI-01 Architecture, widths and reset contract

- Scope: `REQ-ARCH-*`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu.sv:10-33,65-75,95-100`.
- Behaviour: At reset assertion, the PC, interrupt synchronizer and child state blocks respond on negedge i_rst_n as well as clock edges. During normal operation the data path is 32-bit and uses one i_clk, but the reset is therefore asynchronous at the RTL boundary. BIU back-pressure does not change the reset sensitivity. A reset transition between clocks changes state immediately, contrary to the written synchronous reset requirement; illegal instructions have no defined reset interaction.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `issue`
- Related: F-004

### RI-02 Instruction memory connection and PC output

- Scope: `REQ-IMEM-*; REQ-PC-*`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu.sv:79-100,92-93`.
- Behaviour: After reset the PC register drives o_imem_addr and advances by four for sequential instructions. The instruction bus is consumed combinationally, with a synthetic instruction substituted on the synchronized interrupt edge. During BIU stall the PC mux selects the held PC, so the instruction address remains stable. Boundary alignment depends on reset/target configuration; invalid IMEM contents are not trapped, consistent with the specification leaving illegal behavior undefined.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `pass`
- Related: none

### RI-03 Register file, x0 and stall writes

- Scope: `REQ-REG-*; REQ-BIU-10`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_regfile.sv:22-35; rtl/m_vlsit_mrv_cpu_ctrl.sv:64-65`.
- Behaviour: Reset clears all 32 words; the write port updates a nonzero destination on a rising clock edge, and the two read ports are continuous array reads. x0 stays zero because writes to index zero are blocked. During a load wait, however, the controller leaves RegWEn high and the old BIU data can be written repeatedly while PC is held. On the DONE cycle the newly captured read value is available for the final write; the intermediate mutation still violates the stall table.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `issue`
- Related: F-003, PB-03

### RI-04 ALU and branch comparator

- Scope: `REQ-ALU-*; REQ-BR-01`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_alu.sv:17-36; rtl/m_vlsit_mrv_cpu_brcomp.sv:16`.
- Behaviour: The ALU is combinational: select 000 computes add or two's-complement subtract, 110/111 select OR/AND, and 001 passes operand B; unsupported selectors return zero. The comparator returns equality by reducing the XOR result. There is no state to reset and no memory back-pressure path inside these blocks. Arithmetic wraps at 32 bits; branch equality covers equal and unequal operands, while invalid instruction encodings are outside the defined subset.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `pass`
- Related: none

### RI-05 I/S/B/U/J immediate generation

- Scope: `REQ-IMM-*`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_immgen.sv:16-24`.
- Behaviour: The case statement reconstructs and sign-extends I, S, B and J immediates and places U-immediate bits in [31:12]. It is combinational, so reset and BIU stall do not change its behavior except through the selected instruction. B/J low bit is forced to zero and the sign bit is propagated at the upper boundary. Unrecognized selectors return zero; the specification does not require an error response for them.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `pass`
- Related: none

### RI-06 R-type ADD/SUB/AND/OR

- Scope: `REQ-ISA-ADD; REQ-ISA-SUB; REQ-ISA-AND; REQ-ISA-OR`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_ctrl.sv:42-48,67-69; rtl/m_vlsit_mrv_cpu_alu.sv:22-35`.
- Behaviour: The controller selects the ALU function from opcode, funct3 and inst[30], and normal execution writes the ALU result to rd. The paths are combinational and do not issue BIU requests, so ordinary operation advances PC by four; a simultaneous interrupt replaces the decoded instruction before control generation. Operand boundary behavior is 32-bit wrap/bitwise operation. The source testbench contains arithmetic checks, but no run log is present, so end-to-end pass status is not established.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `not-assessable`
- Related: none

### RI-07 I-type ADDI/ANDI/ORI

- Scope: `REQ-ISA-ADDI; REQ-ISA-ANDI; REQ-ISA-ORI`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_ctrl.sv:48,59-69; rtl/m_vlsit_mrv_cpu_immgen.sv:18; rtl/m_vlsit_mrv_cpu_alu.sv:22-35`.
- Behaviour: The controller selects the sign-extended I immediate and chooses add, AND or OR based on funct3. In normal operation the destination receives the ALU value and PC advances by four; with an interrupt edge the synthetic instruction supersedes this decode. There is no independent state or wait path for these operations. Signed immediate extremes and result overflow are representable in the combinational RTL, but the checked-in bench result is unavailable.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `not-assessable`
- Related: none

### RI-08 LW and APB read completion

- Scope: `REQ-ISA-LW; REQ-BIU-01; REQ-BIU-08`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_ctrl.sv:54,63-65; rtl/m_vlsit_mrv_cpu_biu.sv:80-100,127-152`.
- Behaviour: LW forms rs1+imm, asserts MemR, and starts the BIU FSM. The CPU holds PC through IDLE request, SETUP and ACCESS; ACCESS repeats while PREADY is low and captures PRDATA when PREADY is high, then DONE releases the stall so the load result can be written. Reset clears BIU data and state. During back-pressure RegWEn is not masked, and an interrupt edge during the same wait is not retained; PSLVERR/timeout behavior is not specified or implemented.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `issue`
- Related: F-001, F-003, PB-01, PB-03

### RI-09 SW and APB write completion

- Scope: `REQ-ISA-SW; REQ-BIU-02; REQ-BIU-03`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_ctrl.sv:49,62,64; rtl/m_vlsit_mrv_cpu_biu.sv:50-78,80-145`.
- Behaviour: SW forms rs1+imm and captures address, write data and PWRITE for the APB transfer. The registered PSEL/PENABLE outputs sequence setup and access, with PSEL/PENABLE removed on completion; the CPU remains stalled while PREADY is low. The test BFM has wait-state support but every current test configures zero wait states, and no run log is available. A coincident interrupt edge is lost while the store is in progress; bus error/cancel behavior has no contract.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `not-assessable`
- Related: F-001

### RI-10 JAL link and target

- Scope: `REQ-ISA-JAL`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_ctrl.sv:51,58-65; rtl/m_vlsit_mrv_cpu_immgen.sv:22; rtl/m_vlsit_mrv_cpu.sv:79-90`.
- Behaviour: JAL selects PC as operand A and the J immediate as operand B, selects the ALU target, and writes PC+4 to rd. The J immediate encoding supplies a zero low bit; with the project’s word-only IMEM, bit 1 still depends on the immediate and alignment contract. BIU stalls override the PC update, and interrupts replace the instruction. The existing directed source includes an aligned JAL but has not been executed in this review.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `not-assessable`
- Related: none

### RI-11 JALR target alignment and link

- Scope: `REQ-ISA-JALR`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu.sv:77-89; rtl/m_vlsit_mrv_cpu_ctrl.sv:53,58,65; rtl/m_vlsit_mrv_cpu_immgen.sv:18`.
- Behaviour: JALR selects rs1 and the sign-extended I immediate, sends their ALU sum directly to the PC when PCSel[0] is set, and writes PC+4 to rd. There is no mask between the ALU result and PC input. A word-aligned target behaves as the test source expects; values with bit 1 or bit 0 set remain unaligned instead of being cleared. A BIU stall still holds the PC; no instruction-fetch alignment exception path is defined.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `issue`
- Related: F-002, PB-02

### RI-12 BEQ taken and not-taken flow

- Scope: `REQ-ISA-BEQ`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_ctrl.sv:50,56-60; rtl/m_vlsit_mrv_cpu_brcomp.sv:16; rtl/m_vlsit_mrv_cpu.sv:77-85`.
- Behaviour: The comparator checks exact equality. The controller selects branch target only when opcode/funct3 identify BEQ and the comparator is true; otherwise PCSel remains sequential. The B immediate is sign-extended and has a zero low bit. On BIU stall, hold takes precedence over both branch outcomes; interrupt substitution changes the instruction before decode. Source tests include taken and not-taken cases, but there is no simulation result to confirm them.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `not-assessable`
- Related: none

### RI-13 LUI upper-immediate behavior

- Scope: `REQ-ISA-LUI`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_ctrl.sv:52,60-69; rtl/m_vlsit_mrv_cpu_immgen.sv:21`.
- Behaviour: LUI selects the U immediate and the ALU pass-B operation, then writes the resulting upper-constant value to rd. No memory access or internal state exists in this path beyond the register write and PC. The value boundary is the 20-bit encoded immediate shifted into [31:12], with low 12 bits zero. The instruction test source checks representative values, but execution evidence is absent.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `not-assessable`
- Related: none

### RI-14 Interrupt synchronization, edge and priority

- Scope: `REQ-INT-*`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu.sv:63-75,83-93,121-135; rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64-65`.
- Behaviour: The external active-high interrupt is sampled through meta and sync flops and compared with a delayed sync value to create a one-cycle edge. Reset clears all three. On an isolated edge, the synthetic JALR-like instruction selects x1 and PC writeback and the controller chooses the vector target. During BIU stall, however, PCSel is forced to hold while RegWEn stays active; the pulse is not latched and the vector is missed. The existing interrupt test is issued only while the CPU is not deliberately stalled.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `issue`
- Related: F-001, PB-01, F-004, PB-04

### RI-15 BIU APB FSM and registered handshake

- Scope: `REQ-BIU-02; REQ-BIU-03; REQ-BIU-04; REQ-BIU-05; REQ-BIU-06; REQ-BIU-07`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_biu.sv:33-46,50-100,102-152`.
- Behaviour: Reset places the FSM in IDLE and clears output/data registers. A request advances to SETUP, then ACCESS; PREADY low keeps ACCESS and high advances to DONE, where outputs are deasserted and stall is low before returning to IDLE. Address/data/write fields are registered and held when no new request is decoded. The implementation matches the listed transition sequence by static inspection, but no nonzero-wait simulation log, APB assertion report, PSLVERR behavior or timeout contract exists.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `pass`
- Related: none

### RI-16 Illegal instructions, unaligned data and error paths

- Scope: `REQ-ADDR-01; REQ-ILLEGAL-01`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu_ctrl.sv:42-69; rtl/m_vlsit_mrv_cpu_biu.sv:80-152`.
- Behaviour: The specification leaves illegal instruction and unaligned load/store behavior undefined, so no expected architectural outcome can be checked for those cases. The decode logic has no trap or error output, and the BIU exposes PREADY but no PSLVERR or timeout. Normal aligned word operations follow the APB FSM; reset returns the FSM to IDLE. These omissions limit system integration but are not mismatches against an explicitly defined error requirement.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `not-assessable`
- Related: none

### RI-17 Top-level ports, parameters and implementation target

- Scope: `GAP-TOP-IF-01; REQ-PARAM-*`; specification functions and matrix rows listed in the scope.
- RTL: `rtl/m_vlsit_mrv_cpu.sv:10-33; lint/run_lint.sh:1-8; README.md`.
- Behaviour: The top module has clock/reset, interrupt, IMEM and APB ports plus reset/vector parameters. The specification provides component tables but no matching top-level list or legal parameter ranges. The static cross-check therefore has no comparable spec port names. The repository has lint and simulation commands, but no synthesis/SDC/technology target files despite the README wording. No reset-vector override range, alignment assertion, frequency or PPA acceptance criterion can be checked.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `issue`
- Related: F-006, F-007

### RI-18 Verification sources, results and test exit status

- Scope: `GAP-VERIFY-01`; specification functions and matrix rows listed in the scope.
- RTL: `sim/tests/instructions_test/tb.sv:153-170,280-295; sim/tests/fibonacci/tb.sv:110-122,189-192; sim/tests/sort_dmem/tb.sv:89-101,154-157; sim/Makefile:1-75`.
- Behaviour: Three directed programs and testbenches are present, covering arithmetic/control flow, Fibonacci and data-memory sorting. Their failure macros increment counters and print a failure summary but end in unconditional $finish. All current APB BFM wait-state settings are zero. No lint, simulation, CDC/RDC, SDC, synthesis or formal result artifact is present, and this review did not run design tools; therefore source coverage is not evidence of a passing run or of corner-case coverage.
- Expected: The documented reset, normal-flow, back-pressure, simultaneous-event, boundary and error behavior applies; where the specification leaves behavior undefined, no implementation requirement is inferred.
- Result: `issue`
- Related: F-005, F-007

## 3. Potential bugs / Bug tiềm tàng

**EN.** The following scenarios are reproducible from the inspected RTL structure; PB-04 is an inference requiring RDC/timing evidence.

**VI.** Các kịch bản dưới đây suy ra từ cấu trúc RTL đã đọc; PB-04 là inference cần bằng chứng RDC/timing.

### PB-01 stall-vs-interrupt priority

- Location: `rtl/m_vlsit_mrv_cpu.sv:63,83-93; rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64-65`
- Trigger: Raise i_interrupt so its synchronized rising-edge pulse coincides with an APB load or store in SETUP/ACCESS while PREADY is low.
- Behaviour: At the edge, the synthetic interrupt instruction selects x1 and PC writeback, but the controller forces PCSel=2'b10 because i_biu_stall is high. The PC stays at the current memory instruction, the pulse is not stored, and the next cycle returns to the real instruction. The handler vector is never entered; x1 can still be written with the old PC.
- Expected: Retain the edge during the busy interval and service it once at a documented safe boundary, with precise return-PC and in-flight memory-operation semantics.
- Impact: The interrupt is silently dropped and software can miss a required service event; the return register may be modified without vector entry.
- Severity: `High`
- Confidence: `FACT`
- Confirm: Directed simulation with PREADY held low across the interrupt edge; check that one vector entry occurs, x1 contains the defined return PC, and the APB request completes exactly once.
- Verdict: `fix`
- Fix: Latch a pending interrupt and arbitrate it at the BIU completion boundary; suppress duplicate instruction side effects.
- Why: A retained event cannot disappear when the PC hold overrides the one-cycle pulse.

### PB-02 JALR target alignment

- Location: `rtl/m_vlsit_mrv_cpu.sv:77-85; rtl/m_vlsit_mrv_cpu_ctrl.sv:53,58`
- Trigger: Execute JALR with (rs1 + imm) ending in 01, 10 or 11 in address bits [1:0].
- Behaviour: The ALU computes the full 32-bit sum and the PC mux forwards that sum without checking the opcode or clearing its low bits. The next instruction-memory access therefore uses the misaligned value. Aligned target tests do not trigger this path difference.
- Expected: For JALR, clear target bits [1:0] before loading PC, exactly as the specification states; retain the link value PC+4.
- Impact: Control flow can fetch from a non-word boundary in the word-only design and diverges from the specified JALR result.
- Severity: `High`
- Confidence: `FACT`
- Confirm: Directed test the four low-bit patterns of rs1+imm and assert target PC[1:0]==0 plus correct link register contents.
- Verdict: `fix`
- Fix: Add a JALR-only low-two-bit mask on the PC target path.
- Why: The mask implements the explicit target equation without changing the link writeback.

### PB-03 stall register-write gating

- Location: `rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64-65; rtl/m_vlsit_mrv_cpu_regfile.sv:24-30`
- Trigger: Run LW while PREADY remains low for one or more ACCESS cycles and sample the destination register on each stalled edge.
- Behaviour: PCSel holds the PC while stalled, but RegWEn remains high for the load decode. The register-file sequential block writes the registered BIU read-data value on each clock; before completion that value is stale. A later DONE cycle supplies the correct final value, but the in-flight state has already been modified contrary to the stall contract.
- Expected: Do not commit a destination register write until the load completes and the core leaves the stall; keep x0 protected.
- Impact: Transient architectural state changes during a non-retiring instruction, and the behavior becomes unsafe when combined with interrupt injection or future observation/retiming logic.
- Severity: `Medium`
- Confidence: `FACT`
- Confirm: Use a load with at least two PREADY-low ACCESS cycles and assert no register-file write occurs while BIU_stall is high, followed by exactly one correct write on completion.
- Verdict: `fix`
- Fix: Gate RegWEn with !i_biu_stall and verify final-cycle writeback.
- Why: Stall gating prevents premature state updates and matches the specification table.

### PB-04 reset synchronization contract

- Location: `rtl/m_vlsit_mrv_cpu.sv:65-75,95-100; rtl/m_vlsit_mrv_cpu_biu.sv:44-54; rtl/m_vlsit_mrv_cpu_regfile.sv:24-32`
- Trigger: Deassert active-low reset between clock edges or close enough to a clock edge to violate recovery/removal at one or more state elements.
- Behaviour: Each listed always_ff block has an asynchronous negedge reset and samples ordinary data only on posedge i_clk. No reset synchronizer or integration timing contract is present in the RTL/specification pair. A release close to the edge can cause different resettable blocks to leave reset inconsistently; the review has no RDC/STA evidence to establish the actual risk.
- Expected: Either use the specified synchronous reset or define a safe asynchronous-assert/synchronous-release architecture and constrain/check reset release for every state element.
- Impact: Potential metastability or split reset release can corrupt PC, BIU handshake state or register-file state at startup/recovery.
- Severity: `Medium`
- Confidence: `INFERENCE`
- Confirm: Run RDC analysis and reset recovery/removal timing checks; use phase-swept reset deassertion simulation as supplemental evidence.
- Verdict: `fix`
- Fix: Align all state reset style with the selected contract and synchronize release where required.
- Why: A single, checked release policy prevents state elements from resuming on different cycles.

## 4. Findings / Phát hiện

**EN.** Finding severity in the canonical scorecard follows Blocker/Major/Minor/Observation. Detailed blocks also show the gate-script mapping in parentheses.

**VI.** Severity trong scorecard chính thức dùng Blocker/Major/Minor/Observation. Block chi tiết cũng ghi severity được ánh xạ cho script gate trong ngoặc.

### Findings register / Sổ xác nhận phát hiện

Engineer Confirmation remains Pending until the responsible engineer decides.

**EN.** This register contains every F and PB ID.

**VI.** Sổ này chứa mọi mã F và PB.

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| F-001 | Major | A one-cycle interrupt edge is lost while BIU stall holds the PC | `MRV-CPU-SPEC.md §Stall Logic and §Interrupt Logic; rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64-65; rtl/m_vlsit_mrv_cpu.sv:63,83-93` | fix | Pending |  |  |  |
| F-002 | Major | JALR does not clear target address bits [1:0] | `MRV-CPU-SPEC.md §Supported Instructions (jalr); rtl/m_vlsit_mrv_cpu.sv:77-85; rtl/m_vlsit_mrv_cpu_ctrl.sv:53,58` | fix | Pending |  |  |  |
| F-003 | Major | Register writes remain enabled during a BIU stall | `MRV-CPU-SPEC.md §Stall Logic table; rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64; rtl/m_vlsit_mrv_cpu_regfile.sv:24-30` | fix | Pending |  |  |  |
| F-004 | Major | RTL reset is asynchronous although the specification requires synchronous reset | `MRV-CPU-SPEC.md §Architecture; rtl/m_vlsit_mrv_cpu.sv:65-75,95-100; rtl/m_vlsit_mrv_cpu_biu.sv:44-46,50-54,102-107,147-150; rtl/m_vlsit_mrv_cpu_regfile.sv:24-32` | fix | Pending |  |  |  |
| F-005 | Minor | Testbench assertion failures do not produce a failing process exit | `sim/tests/instructions_test/tb.sv:153-170,280-295; sim/tests/fibonacci/tb.sv:110-122,189-192; sim/tests/sort_dmem/tb.sv:89-101,154-157` | fix | Pending |  |  |  |
| F-006 | Minor | The specification omits the CPU top-level ports and parameter contract | `MRV-CPU-SPEC.md §Hardware Components; rtl/m_vlsit_mrv_cpu.sv:10-33` | fix | Pending |  |  |  |
| F-007 | Observation | Synthesis, SDC and implementation evidence are absent despite the README claim | `README.md; lint/run_lint.sh; repository file inventory and artifact scan dated 2026-12-13` | fix | Pending |  |  |  |
| PB-01 | Major | stall-vs-interrupt priority | `rtl/m_vlsit_mrv_cpu.sv:63,83-93; rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64-65` | fix | Pending |  |  |  |
| PB-02 | Major | JALR target alignment | `rtl/m_vlsit_mrv_cpu.sv:77-85; rtl/m_vlsit_mrv_cpu_ctrl.sv:53,58` | fix | Pending |  |  |  |
| PB-03 | Minor | stall register-write gating | `rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64-65; rtl/m_vlsit_mrv_cpu_regfile.sv:24-30` | fix | Pending |  |  |  |
| PB-04 | Minor | reset synchronization contract | `rtl/m_vlsit_mrv_cpu.sv:65-75,95-100; rtl/m_vlsit_mrv_cpu_biu.sv:44-54; rtl/m_vlsit_mrv_cpu_regfile.sv:24-32` | fix | Pending |  |  |  |

### F-001 A one-cycle interrupt edge is lost while BIU stall holds the PC

- Severity: `High` (scorecard: `Major`)
- Evidence: `MRV-CPU-SPEC.md §Stall Logic and §Interrupt Logic; rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64-65; rtl/m_vlsit_mrv_cpu.sv:63,83-93`
- Assessment: The specification says interrupt has highest priority over normal PC update and describes the stall override separately. The controller forces PCSel=2'b10 whenever BIU stall is high. The top-level interrupt detector is a one-cycle rising-edge pulse and no pending bit retains it. If that pulse coincides with an APB transfer, the PC holds, the edge disappears, and execution returns to the interrupted stream without entering the vector. Because the synthetic instruction still selects PC writeback and register write enable, x1 may be written even though the vector jump is suppressed.
- Verdict: `fix`
- Fix: Latch a pending interrupt through BIU busy cycles and service it once at a defined instruction boundary after the in-flight APB operation completes; explicitly define whether the interrupted memory instruction retires before the ISR. Gate register writes consistently during stall.
- Why: This change aligns the implementation or evidence package with the stated contract and removes the specific mismatch or sign-off blind spot.

```systemverilog
// Retain an interrupt until a safe, non-stalled acceptance boundary.
```

### F-002 JALR does not clear target address bits [1:0]

- Severity: `High` (scorecard: `Major`)
- Evidence: `MRV-CPU-SPEC.md §Supported Instructions (jalr); rtl/m_vlsit_mrv_cpu.sv:77-85; rtl/m_vlsit_mrv_cpu_ctrl.sv:53,58`
- Assessment: The specification defines the JALR target as (rs1 + imm) & ~3. The RTL adds rs1 and the immediate in the ALU and sends the unmodified ALU result to the PC whenever PCSel selects a jump. No JALR-specific alignment mask is present. Existing instruction-test addresses are already word-aligned, so their source cannot demonstrate the required low-bit clearing behavior.
- Verdict: `fix`
- Fix: Apply a JALR-only target mask before the PC input, clearing bits [1:0], and add a directed check using each low-bit pattern.
- Why: This change aligns the implementation or evidence package with the stated contract and removes the specific mismatch or sign-off blind spot.

```systemverilog
assign w_pc_target = w_is_jalr ? {w_alu_out[31:2], 2'b00} : w_alu_out;
assign w_pc_new = ... w_pc_target ...;
```

### F-003 Register writes remain enabled during a BIU stall

- Severity: `High` (scorecard: `Major`)
- Evidence: `MRV-CPU-SPEC.md §Stall Logic table; rtl/m_vlsit_mrv_cpu_ctrl.sv:58,64; rtl/m_vlsit_mrv_cpu_regfile.sv:24-30`
- Assessment: The stall table requires RegWEn=0 while BIU_stall=1. The controller masks PCSel with i_biu_stall at line 58, but o_reg_wen is only the inverse of branch/store decode at line 64. During a load wait, the register file therefore writes its current (stale) registered BIU read-data value on each stalled edge. The final load value is captured before the DONE cycle, but intermediate writes violate the stated no-write stall contract and can combine with interrupt injection.
- Verdict: `fix`
- Fix: Qualify register write enable with !i_biu_stall, then preserve the final load/interrupt commit at the first non-stalled cycle.
- Why: This change aligns the implementation or evidence package with the stated contract and removes the specific mismatch or sign-off blind spot.

```systemverilog
assign o_reg_wen = ~i_biu_stall & ~w_b_type & ~w_s_type;
```

### F-004 RTL reset is asynchronous although the specification requires synchronous reset

- Severity: `High` (scorecard: `Major`)
- Evidence: `MRV-CPU-SPEC.md §Architecture; rtl/m_vlsit_mrv_cpu.sv:65-75,95-100; rtl/m_vlsit_mrv_cpu_biu.sv:44-46,50-54,102-107,147-150; rtl/m_vlsit_mrv_cpu_regfile.sv:24-32`
- Assessment: The specification explicitly says active-low synchronous reset. The PC, interrupt synchronizer, BIU state/output/data registers and register file use always_ff blocks sensitive to both posedge i_clk and negedge i_rst_n, making reset assertion asynchronous. This changes reset timing at the CPU boundary. Reset deassertion is also not visibly synchronized before it reaches these state elements; the dynamic and RDC consequences were not measured.
- Verdict: `fix`
- Fix: Make the state reset behavior synchronous to i_clk as specified, or revise the specification and top-level integration contract if asynchronous assertion is intentional; define safe reset release and check all resettable state consistently.
- Why: This change aligns the implementation or evidence package with the stated contract and removes the specific mismatch or sign-off blind spot.

```systemverilog
always_ff @(posedge i_clk) begin
  if (!i_rst_n) reg_pc <= PARA_RESET_VECTOR;
  else reg_pc <= w_pc_new;
end
```

### F-005 Testbench assertion failures do not produce a failing process exit

- Severity: `Medium` (scorecard: `Minor`)
- Evidence: `sim/tests/instructions_test/tb.sv:153-170,280-295; sim/tests/fibonacci/tb.sv:110-122,189-192; sim/tests/sort_dmem/tb.sv:89-101,154-157`
- Assessment: The testbenches increment failure counters and print SOME TESTS FAILED, then call $finish unconditionally. The Makefile can therefore receive a successful simulator exit even when an assertion failed, allowing automated runs to report success incorrectly. This is a source-level observation; the tests were not executed in this review.
- Verdict: `fix`
- Fix: Use $fatal(1, ...) or the simulator's explicit nonzero finish status when tests_failed is nonzero; keep the passing path as a normal finish.
- Why: This change aligns the implementation or evidence package with the stated contract and removes the specific mismatch or sign-off blind spot.

```systemverilog
if (tests_failed != 0) $fatal(1, "%0d test(s) failed", tests_failed);
$finish;
```

### F-006 The specification omits the CPU top-level ports and parameter contract

- Severity: `Medium` (scorecard: `Minor`)
- Evidence: `MRV-CPU-SPEC.md §Hardware Components; rtl/m_vlsit_mrv_cpu.sv:10-33`
- Assessment: The specification lists component-level IMEM and BIU/APB ports but has no table for the instantiated top module. The RTL exposes 12 top-level ports and two parameters, including clock/reset, interrupt, IMEM, APB and vector defaults. The static cross-check consequently reports 12 extra RTL ports and no comparable parameters; this is an interface-documentation gap, not twelve independent RTL defects.
- Verdict: `fix`
- Fix: Add the m_vlsit_mrv_cpu top-level port and parameter table, including direction, width, reset polarity/timing, interrupt behavior, default vectors and legal/alignment ranges.
- Why: This change aligns the implementation or evidence package with the stated contract and removes the specific mismatch or sign-off blind spot.

```systemverilog
Document the existing top-level ports and parameter ranges; no RTL snippet applies.
```

### F-007 Synthesis, SDC and implementation evidence are absent despite the README claim

- Severity: `Low` (scorecard: `Observation`)
- Evidence: `README.md; lint/run_lint.sh; repository file inventory and artifact scan dated 2026-12-13`
- Assessment: The README advertises RTL, simulation, lint and synthesis flows, but the repository contains no synthesis script, SDC, library/corner definition, mapped netlist, timing report, area report, power report, CDC/RDC report or simulation result log. Static structure can be reviewed, but ASIC feasibility, timing closure and mapped PPA cannot be concluded from the checked-in evidence.
- Verdict: `fix`
- Fix: Either remove the unsupported synthesis-flow claim or add a reproducible synthesis/implementation flow with named library and PVT assumptions, SDC, versioned reports and run date; add CDC/RDC and simulation result artifacts separately.
- Why: This change aligns the implementation or evidence package with the stated contract and removes the specific mismatch or sign-off blind spot.

```systemverilog
Add a reproducible synthesis/SDC flow or remove the unsupported synthesis claim; no RTL snippet applies.
```

## 5. Actions / Hành động

**EN.** The priority sequence is listed in chapter 21. Proposed verdicts are not engineer decisions; the findings register remains Pending.

**VI.** Thứ tự ưu tiên nằm ở chương 21. Verdict là đề xuất của reviewer, không phải quyết định kỹ sư; các dòng trong sổ vẫn Pending.

## 6. Limits / Giới hạn

**EN.** No Verilator lint, simulation, formal, CDC/RDC, SDC or synthesis run was performed. Those tools require user approval under the review workflow. No source RTL/spec edit was made. The deep-check reset warning is structural and is treated as an inference about release risk, not proof of a silicon failure.

**VI.** Review chưa chạy Verilator lint, simulation, formal, CDC/RDC, SDC hoặc synthesis. Quy trình yêu cầu người dùng duyệt trước khi chạy các tool đó. Không sửa RTL/spec. Cảnh báo reset của deep-check chỉ là phân tích cấu trúc và rủi ro khi nhả reset, không phải bằng chứng lỗi silicon.


