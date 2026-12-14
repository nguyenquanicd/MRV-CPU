# Function: Build and validate MRV-CPU ROM firmware images.
# Author: MRV-CPU contributors
# GitHub: https://github.com/nguyenquanicd/MRV-CPU

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory


CONFIGURABLE = "configurable_cpu"
LEGACY = ("single_cycle", "multi_cycle")
COMMON = (
    ("LUI", 0x7F, 0x37, "d"),
    ("ADDI", 0x707F, 0x0013, "da"),
    ("LW", 0x707F, 0x2003, "da"),
    ("SW", 0x707F, 0x2023, "ab"),
    ("BEQ", 0x707F, 0x0063, "ab"),
    ("JAL", 0x7F, 0x6F, "d"),
    ("JALR", 0x707F, 0x0067, "da"),
)
LEGACY_ONLY = (
    ("ADD", 0xFE00707F, 0x00000033, "dab"),
    ("SUB", 0xFE00707F, 0x40000033, "dab"),
    ("AND", 0xFE00707F, 0x00007033, "dab"),
    ("OR", 0xFE00707F, 0x00006033, "dab"),
    ("ANDI", 0x707F, 0x7013, "da"),
    ("ORI", 0x707F, 0x6013, "da"),
)
CONFIGURABLE_ONLY = (
    ("BNE", 0x707F, 0x1063, "ab"),
    ("BSETI", 0xFE00707F, 0x28001013, "da"),
    ("BCLRI", 0xFE00707F, 0x48001013, "da"),
    ("BEXTI", 0xFE00707F, 0x48005013, "da"),
    ("CSRRW", 0x707F, 0x1073, "da"),
    ("CSRRS", 0x707F, 0x2073, "da"),
    ("CSRRC", 0x707F, 0x3073, "da"),
    ("MRET", 0xFFFFFFFF, 0x30200073, ""),
    ("WFI", 0xFFFFFFFF, 0x10500073, ""),
)
MACHINE_CSRS = {0x300, 0x304, 0x305, 0x340, 0x341, 0x342, 0x343, 0x344}
REG_SHIFT = {"d": 7, "a": 15, "b": 20}


def decode(word, address, cpu):
    allowed = CONFIGURABLE_ONLY if cpu == CONFIGURABLE else LEGACY_ONLY
    for name, mask, encoding, operands in COMMON + allowed:
        if word & mask != encoding:
            continue
        if cpu == CONFIGURABLE and any(
            (word >> REG_SHIFT[operand]) & 0x10 for operand in operands
        ):
            raise ValueError(f"{address:#010x}: {name} uses a register above x15")
        if name.startswith("CSR") and word >> 20 not in MACHINE_CSRS:
            raise ValueError(f"{address:#010x}: unsupported CSR {word >> 20:#05x}")
        return name
    raise ValueError(f"{address:#010x}: unsupported {cpu} instruction {word:#010x}")


def direct_target(name, word, address):
    if name in ("BEQ", "BNE"):
        offset = ((word >> 31) << 12) | (((word >> 7) & 1) << 11)
        offset |= (((word >> 25) & 0x3F) << 5) | (((word >> 8) & 0xF) << 1)
        sign = 1 << 12
    elif name == "JAL":
        offset = ((word >> 31) << 20) | (((word >> 12) & 0xFF) << 12)
        offset |= (((word >> 20) & 1) << 11) | (((word >> 21) & 0x3FF) << 1)
        sign = 1 << 20
    else:
        return None
    return (address + (offset ^ sign) - sign) & 0xFFFFFFFF


def read_executable(elf, options):
    if len(elf) < 52 or elf[:7] != b"\x7fELF\x01\x01\x01":
        raise ValueError("expected a little-endian ELF32 file")
    header = struct.unpack_from("<HHIIIIIHHHHHH", elf, 16)
    kind, machine, version, entry, phoff, shoff, flags = header[:7]
    ehsize, phsize, phcount, shsize, shcount, _ = header[7:]
    if (kind, machine, version, ehsize) != (2, 243, 1, 52) or flags:
        raise ValueError("expected a linked RISC-V ELF32 with plain ILP32 flags")
    if entry != options.reset_vector:
        raise ValueError(f"ELF entry {entry:#010x} does not match the reset vector")
    if (phsize, shsize) != (32, 40) or not phcount or not shcount:
        raise ValueError("missing standard ELF program or section headers")
    if phoff + phsize * phcount > len(elf) or shoff + shsize * shcount > len(elf):
        raise ValueError("truncated ELF headers")
    segments = [
        struct.unpack_from("<8I", elf, phoff + idx * phsize)
        for idx in range(phcount)
    ]
    sections = []
    rom_end = options.rom_base + options.rom_bytes
    for idx in range(shcount):
        _, section_type, flags, addr, offset, count, *_ = struct.unpack_from(
            "<10I", elf, shoff + idx * shsize
        )
        if count == 0 or not flags & 2:
            continue
        if section_type != 1 or flags & 1 or not flags & 4:
            raise ValueError(f"{addr:#010x}: allocated section must be read-only code")
        if addr % 4 or count % 4 or not options.rom_base <= addr < addr + count <= rom_end:
            raise ValueError(f"{addr:#010x}: section is misaligned or outside the ROM")
        if offset + count > len(elf) or not any(
            kind == 1 and pflags & 1 and vaddr == paddr
            and offset - fileoff == addr - vaddr
            and fileoff <= offset <= offset + count <= fileoff + filesz
            and vaddr <= addr <= addr + count <= vaddr + memsz
            for kind, fileoff, vaddr, paddr, filesz, memsz, pflags, _ in segments
        ):
            raise ValueError(f"{addr:#010x}: section has no matching executable load segment")
        sections.append((addr, elf[offset:offset + count]))

    sections.sort()
    words = {}
    counts = Counter()
    end = options.rom_base
    for addr, code in sections:
        if addr < end:
            raise ValueError(f"{addr:#010x}: overlapping executable sections")
        end = addr + len(code)
        for offset, (word,) in enumerate(struct.iter_unpack("<I", code)):
            pc = addr + offset * 4
            name = decode(word, pc, options.cpu)
            words[pc] = (word, name)
            counts[name] += 1
    for vector in (options.reset_vector, options.trap_vector):
        if vector not in words:
            raise ValueError(f"{vector:#010x}: vector has no instruction")
    for pc, (word, name) in words.items():
        target = direct_target(name, word, pc)
        if target is not None and target not in words:
            raise ValueError(f"{pc:#010x}: {name} target {target:#010x} has no instruction")
    return sections, counts


def image_binary(sections):
    base = sections[0][0]
    image = bytearray(sections[-1][0] + len(sections[-1][1]) - base)
    for addr, data in sections:
        start = addr - base
        image[start:start + len(data)] = data
    return bytes(image)


def package(output, options):
    sections, counts = read_executable((output / "rom.elf").read_bytes(), options)
    code_bytes = sum(len(data) for _, data in sections)
    if options.max_code_bytes is not None and code_bytes > options.max_code_bytes:
        raise ValueError(f"code uses {code_bytes} bytes, limit is {options.max_code_bytes}")
    binary = (output / "rom.bin").read_bytes()
    if binary != image_binary(sections):
        raise ValueError("objcopy binary differs from the validated ELF section contents")
    binary_base = sections[0][0]
    with (output / "imem.hex").open("w", encoding="utf-8", newline="\n") as rtl:
        for addr, data in sections:
            rtl.write(f"@{(addr - options.rom_base) // 4:08x}\n")
            start = addr - binary_base
            words = struct.iter_unpack("<I", binary[start:start + len(data)])
            rtl.writelines(f"{word:08x}\n" for (word,) in words)
    if options.rom == "macro":
        offset = binary_base - options.rom_base
        with (output / "rom-macro-model.hex").open("w", encoding="utf-8", newline="\n") as macro:
            macro.writelines("00000000\n" for _ in range(offset // 4))
            macro.writelines(f"{word:08x}\n" for (word,) in struct.iter_unpack("<I", binary))
            remaining = options.rom_bytes - offset - len(binary)
            macro.writelines("00000000\n" for _ in range(remaining // 4))
    manifest = {
        "cpu": options.cpu,
        "schedule": options.schedule,
        "rom": options.rom,
        "rom_base": options.rom_base,
        "rom_bytes": options.rom_bytes,
        "reset_vector": options.reset_vector,
        "trap_vector": options.trap_vector,
        "binary_base": binary_base,
        "binary_bytes": len(binary),
        "code_bytes": code_bytes,
        "instruction_counts": dict(sorted(counts.items())),
        "sections": [{"address": addr, "bytes": len(data)} for addr, data in sections],
        "sha256": {
            path.name: hashlib.sha256(path.read_bytes()).hexdigest()
            for path in sorted(output.iterdir()) if path.is_file()
        },
    }
    (output / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    return manifest


def validate_options(options):
    base, size = options.rom_base, options.rom_bytes
    if base < 0 or size < 8 or base % 4 or size % 4 or base + size > 1 << 32:
        raise ValueError("ROM must be a word-aligned, nonempty 32-bit address window")
    if len({options.reset_vector, options.trap_vector}) != 2:
        raise ValueError("reset and trap vectors must be distinct")
    for vector in (options.reset_vector, options.trap_vector):
        if vector % 4 or not base <= vector < base + size:
            raise ValueError(f"vector {vector:#x} is misaligned or outside the ROM")
    if options.max_code_bytes is not None and options.max_code_bytes < 1:
        raise ValueError("maximum code bytes must be positive")
    if options.cpu in LEGACY:
        if options.rom != "rtl" or options.schedule is not None:
            raise ValueError("legacy CPUs use combinational ROM and have a fixed schedule")
        if size & (size - 1) or base % size:
            raise ValueError("legacy imem requires a power-of-two depth and base aligned to depth")
    if options.rom == "macro" and options.schedule not in (2, 3, 4):
        raise ValueError("the synchronous ROM macro requires configurable schedule 2, 3, or 4")


def link_script(options):
    sections = [
        (options.trap_vector, ".vectors", "KEEP(*(.vectors .vectors.* .interrupt .interrupt.*))"),
        (options.reset_vector, ".text", "KEEP(*(.text.start)) *(.text .text.*)"),
    ]
    commands = "\n".join(
        f"  {name} {address:#x} : {{ {body} }} > ROM"
        for address, name, body in sorted(sections)
    )
    return (
        "OUTPUT_ARCH(riscv)\nENTRY(_start)\n"
        f"MEMORY {{ ROM (rx) : ORIGIN = {options.rom_base:#x}, LENGTH = {options.rom_bytes:#x} }}\n"
        f"SECTIONS {{\n{commands}\n}}\n"
    )


def build(options):
    validate_options(options)
    output = options.out.resolve()
    if output.exists():
        raise FileExistsError(f"output already exists: {output}")
    output.parent.mkdir(parents=True, exist_ok=True)
    source_paths = [path.resolve(strict=True) for path in options.source]
    march = "rv32i_zicsr_zbs" if options.cpu == CONFIGURABLE else "rv32i"
    prefix = options.prefix
    # Resolve a path prefix before changing cwd for subprocesses.
    if Path(prefix).parent != Path(".") or "/" in prefix or "\\" in prefix:
        prefix = str(Path(prefix).resolve())
    with TemporaryDirectory(prefix=".vlsit-rom-", dir=output.parent) as temp:
        staged = Path(temp) / "image"
        staged.mkdir()
        (staged / "rom.ld").write_text(link_script(options), encoding="utf-8")
        subprocess.run(
            [prefix + "gcc", f"-march={march}", "-mabi=ilp32", "-mno-relax",
             "-nostdlib", "-nostartfiles", "-Wl,--no-relax,-Map=rom.map", "-T", "rom.ld",
             "-o", "rom.elf", *map(str, source_paths)],
            check=True, cwd=staged,
        )
        subprocess.run(
            [prefix + "objcopy", "-O", "binary", "--gap-fill", "0", "rom.elf", "rom.bin"],
            check=True, cwd=staged,
        )
        with (staged / "rom.disasm").open("w", encoding="utf-8") as listing:
            subprocess.run(
                [prefix + "objdump", "-d", "-M", "no-aliases", "rom.elf"],
                check=True, cwd=staged, stdout=listing,
            )
        manifest = package(staged, options)
        # Reserve the destination exclusively before moving validated artifacts.
        output.mkdir()
        for path in staged.iterdir():
            path.rename(output / path.name)
    return manifest


def number(text):
    return int(text, 0)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__ or "Build validated MRV-CPU firmware")
    commands = parser.add_subparsers(dest="command", required=True)
    compile_rom = commands.add_parser("build", help="assemble, link, and package a ROM image")
    compile_rom.add_argument("--cpu", choices=(*LEGACY, CONFIGURABLE), required=True)
    compile_rom.add_argument("--rom", choices=("rtl", "macro"), default="rtl")
    compile_rom.add_argument("--schedule", type=int, choices=(1, 2, 3, 4))
    for key in ("rom-base", "rom-bytes", "reset-vector", "trap-vector"):
        compile_rom.add_argument("--" + key, type=number, required=True)
    compile_rom.add_argument("--max-code-bytes", type=number)
    compile_rom.add_argument("--prefix", default="riscv64-unknown-elf-")
    compile_rom.add_argument("--out", type=Path, required=True)
    compile_rom.add_argument("source", type=Path, nargs="+")
    options = parser.parse_args(argv)
    if any(path.suffix not in (".s", ".S") for path in options.source):
        parser.error("sources must be assembly files with a .s or .S suffix")
    try:
        manifest = build(options)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"error: {error}\n")
    print(f"Code {manifest['code_bytes']} bytes, binary {manifest['binary_bytes']} bytes, "
          f"ROM {manifest['rom_bytes']} bytes. Images in {options.out}.")


if __name__ == "__main__":
    main()
