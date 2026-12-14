"""G3 known-answer qualification for the independent HDS instruction oracle."""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "models"))
from isa_model import CPU, MCAUSE, MEPC, MSTATUS, MTVAL, decode


class Qualification(unittest.TestCase):
    def test_each_encoding_and_unsupported_encodings(self):
        cases = {
            0x123450b7:"LUI", 0xfff08093:"ADDI", 0x0000a103:"LW", 0x0020a223:"SW",
            0x00208463:"BEQ", 0xfe209ee3:"BNE", 0x008000ef:"JAL", 0x001080e7:"JALR",
            0x29f09093:"BSETI", 0x49f09093:"BCLRI", 0x49f0d093:"BEXTI",
            0x34009173:"CSRRW", 0x34002173:"CSRRS", 0x3400b173:"CSRRC",
            0x30200073:"MRET", 0x10500073:"WFI",
        }
        for word, mnemonic in cases.items():
            with self.subTest(mnemonic=mnemonic):
                self.assertEqual(decode(word), mnemonic)
        for word in (0x00000813, 0x00080813, 0x00000f33, 0x68009093, 0x105000f3):
            self.assertIsNone(decode(word))

    def test_wrap_bit31_and_x0(self):
        core = CPU()
        self.assertEqual(core.step(0x123450b7).register_write, (1, 0x12345000))
        self.assertEqual(core.step(0xfff00093).register_write, (1, 0xffffffff))
        self.assertEqual(core.step(0x00108093).register_write, (1, 0))
        self.assertEqual(core.step(0x29f09093).register_write, (1, 0x80000000))
        self.assertEqual(core.step(0x49f0d113).register_write, (2, 1))
        self.assertEqual(core.step(0x49f09093).register_write, (1, 0))
        self.assertIsNone(core.step(0xfff00013).register_write)
        self.assertEqual(core.registers[0], 0)

    def test_taken_and_untaken_and_negative_offset(self):
        core = CPU()
        self.assertEqual(core.step(0x00000463).next_pc, 0x1008)
        self.assertEqual(core.step(0x00001163).next_pc, 0x100c)  # bne x0,x0,+2
        self.assertEqual(core.step(0xffdff0ef).next_pc, 0x1008)  # jal x1,-4
        self.assertEqual(core.registers[1], 0x1010)
        core.registers[1] = 0x1020
        self.assertEqual(core.step(0x001080e7).next_pc, 0x1020)

    def test_misaligned_jalr_cannot_write_link(self):
        core = CPU()
        core.registers[1:3] = [0x1020, 0x7654]
        fault = core.step(0x00308167)
        self.assertEqual((fault.trap_cause, fault.next_pc), (0, 0x100))
        self.assertIsNone(fault.register_write)
        self.assertEqual(core.registers[2], 0x7654)
        self.assertEqual((core.csr[MEPC], core.csr[MTVAL]), (0x1000, 0x1022))

    def test_aligned_io_and_error_halt(self):
        core = CPU()
        core.registers[1:3] = [0x2000, 0x1234]
        self.assertEqual(core.step(0x0020a223).bus_command, (True, 0x2004, 0x1234))
        self.assertEqual(core.step(0x0000a103, apb_read=42).register_write, (2, 42))
        failure = core.step(0x0000a103, apb_error=True)
        self.assertEqual((failure.pc, failure.next_pc, failure.retired), (0x1008, 0x1008, False))
        self.assertEqual(core.registers[2], 42)
        with self.assertRaises(ValueError):
            core.step(0x00000013)

    def test_csr_wfi_and_vectored_return(self):
        core = CPU(vector=0x101)
        core.registers[1] = 8
        self.assertEqual(core.step(0x30009173).register_write, (2, 0x1800))
        self.assertEqual(core.step(0x10500073).next_pc, 0x1008)
        with self.assertRaises(ValueError):
            core.step(0x00000013)
        entry = core.admit_irq(17)
        self.assertEqual((entry.next_pc, core.csr[MCAUSE], core.csr[MEPC]), (0x144, 0x80000011, 0x1008))
        self.assertEqual(core.csr[MSTATUS], 0x1880)
        self.assertEqual(core.step(0x30200073).next_pc, 0x1008)
        self.assertEqual(core.csr[MSTATUS], 0x1888)


if __name__ == "__main__":
    unittest.main(verbosity=2)
