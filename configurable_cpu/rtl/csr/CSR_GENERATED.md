# Generated CSR block

Do not edit these files by hand (rule R-073). Change the workbook and run `vlsit_csr_generate.py generate` again (R-074).

| Item | Value |
|---|---|
| Generator | C:\HQuan\102_MyGithub\APB-CSR-Generator\CSR_Generation.py |
| Generator commit | a5ec92e |
| Workbook | C:\HQuan\102_MyGithub\MRV-CPU\docs\VLSIT_MRV_CPU_HDS\MRV_CPU_CSR.xlsx |
| Workbook SHA-256 | 722a7cd26ba2750195468ad6357f0873bbed7404084784c89d810778a04ca852 |
| Sheet | CSR |
| Module | m_vlsit_csr_mrv_cpu |
| Synchronizer module | m_vlsit_csr_sync (the generator calls it m_csr_sync; renamed for the m_vlsit_ prefix) |
| Generator version | 3.7 |
| PARA_ASYNCHRONOUS default | 0 (register clock = i_clk_apb) |
| Registers | 4 |
| Generated | 2026-12-14T05:18:27 |
| Ports | 24 (checked against the workbook) |

| File | SHA-256 |
|---|---|
| m_vlsit_csr_mrv_cpu.sv | 337f3566a029fb856fe4c0ac84e761c19a468282393fbf0c9cc75e9027dade93 |

The CPU includes the same-clock generated module only. Its optional asynchronous adapter is generated in the staging directory and is not in the production filelist.
