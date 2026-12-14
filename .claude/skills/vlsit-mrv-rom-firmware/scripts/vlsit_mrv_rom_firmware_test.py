# Function: Test MRV-CPU ROM validation and packaging with linked ELF fixtures.
# Author: MRV-CPU contributors
# GitHub: https://github.com/nguyenquanicd/MRV-CPU

from pathlib import Path
import struct
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest

from vlsit_mrv_rom_firmware import build, decode, package, validate_options


def options(**overrides):
    values = dict(
        cpu="configurable_cpu", rom="macro", schedule=2, rom_base=0x1000,
        rom_bytes=0x40, trap_vector=0x1004, reset_vector=0x1020,
        max_code_bytes=None,
    )
    values.update(overrides)
    return SimpleNamespace(**values)


def elf_fixture(config, reset=0x0000006F, trap=0x30200073):
    words = [(config.trap_vector, trap), (config.reset_vector, reset)]
    elf = bytearray(0x128)
    elf[:7] = b"\x7fELF\x01\x01\x01"
    struct.pack_into(
        "<HHIIIIIHHHHHH", elf, 16, 2, 243, 1, config.reset_vector,
        52, 160, 0, 52, 32, 2, 40, 3, 0,
    )
    for idx, (address, word) in enumerate(words):
        offset = 0x120 + idx * 4
        struct.pack_into(
            "<8I", elf, 52 + idx * 32, 1, offset, address, address, 4, 4, 5, 4
        )
        struct.pack_into(
            "<10I", elf, 200 + idx * 40, 0, 1, 6, address, offset, 4, 0, 0, 4, 0
        )
        struct.pack_into("<I", elf, offset, word)
    return bytes(elf)


def fixture_files(output, config):
    elf = elf_fixture(config)
    (output / "rom.elf").write_bytes(elf)
    gap = config.reset_vector - config.trap_vector - 4
    (output / "rom.bin").write_bytes(elf[0x120:0x124] + bytes(gap) + elf[0x124:])


class FirmwareTests(unittest.TestCase):
    def test_profile_encodings(self):
        common = dict(LUI=0x123457B7, ADDI=0xFFF78793, LW=0x0007A783,
                      SW=0x00F7A023, BEQ=0x00F78063, JAL=0x000007EF, JALR=0x00078067)
        legacy = dict(ADD=0x01FF8FB3, SUB=0x41FF8FB3, AND=0x01FFFFB3,
                      OR=0x01FFEFB3, ANDI=0xFFF8F793, ORI=0xFFF8E793)
        configurable = dict(BNE=0x00F79063, BSETI=0x29F79793, BCLRI=0x49F79793,
                            BEXTI=0x49F7D793, CSRRW=0x300797F3, CSRRS=0x3447A7F3,
                            CSRRC=0x3047B7F3, MRET=0x30200073, WFI=0x10500073)
        for cpu, encodings in (("single_cycle", legacy), ("multi_cycle", legacy),
                               ("configurable_cpu", configurable)):
            for name, word in {**common, **encodings}.items():
                with self.subTest(cpu=cpu, name=name):
                    self.assertEqual(decode(word, 0, cpu), name)

    def test_unsupported_words(self):
        for cpu, word, error in (
            ("single_cycle", 0x00001063, "unsupported"),
            ("multi_cycle", 0x00000097, "unsupported"),
            ("configurable_cpu", 0x00000001, "unsupported"),
            ("configurable_cpu", 0x00000813, "above x15"),
            ("configurable_cpu", 0x49085813, "above x15"),
            ("configurable_cpu", 0x345027F3, "unsupported CSR"),
            ("configurable_cpu", 0x08005013, "unsupported"),
            ("configurable_cpu", 0x00000033, "unsupported"),
        ):
            with self.subTest(cpu=cpu, word=word), self.assertRaisesRegex(ValueError, error):
                decode(word, 0, cpu)

    def test_binary_and_hex_mapping(self):
        config = options(max_code_bytes=8)
        validate_options(config)
        with TemporaryDirectory() as folder:
            output = Path(folder)
            fixture_files(output, config)
            report = package(output, config)
            self.assertEqual(report["binary_base"], 0x1004)
            self.assertEqual(report["binary_bytes"], 32)
            self.assertEqual(report["code_bytes"], 8)
            self.assertEqual(report["instruction_counts"], {"JAL": 1, "MRET": 1})
            rtl = (output / "imem.hex").read_text(encoding="utf-8").splitlines()
            self.assertEqual(rtl, ["@00000001", "30200073", "@00000008", "0000006f"])
            macro = (output / "rom-macro-model.hex").read_text(encoding="utf-8").splitlines()
            expected = ["00000000"] * 16
            expected[1], expected[8] = "30200073", "0000006f"
            self.assertEqual(macro, expected)

    def test_inconsistent_input_cannot_package(self):
        config = options()
        with TemporaryDirectory() as folder:
            output = Path(folder)
            fixture_files(output, config)
            with self.assertRaisesRegex(ValueError, "limit is 4"):
                package(output, options(max_code_bytes=4))
            (output / "rom.bin").write_bytes(b"bad binary")
            with self.assertRaisesRegex(ValueError, "differs"):
                package(output, config)
            (output / "rom.elf").write_bytes(elf_fixture(config, reset=0x0040006F))
            with self.assertRaisesRegex(ValueError, "target .* has no instruction"):
                package(output, config)
            (output / "rom.elf").write_bytes(elf_fixture(config))
            with self.assertRaisesRegex(ValueError, "vector has no instruction"):
                package(output, options(trap_vector=0x1008))
            with self.assertRaisesRegex(ValueError, "does not match"):
                package(output, options(reset_vector=0x1024))
            self.assertFalse((output / "imem.hex").exists())

    def test_illegal_configurations(self):
        for config in (
            options(schedule=1),
            options(cpu="single_cycle"),
            options(cpu="multi_cycle", schedule=None, rom="rtl", rom_base=0x1004),
            options(trap_vector=0x1002),
            options(rom_bytes=0x20),
        ):
            with self.assertRaises(ValueError):
                validate_options(config)

    def test_existing_output_is_preserved(self):
        with TemporaryDirectory() as folder:
            with self.assertRaises(FileExistsError):
                build(options(out=Path(folder)))


if __name__ == "__main__":
    unittest.main()
