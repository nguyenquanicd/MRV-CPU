"""Independent architectural oracle for MRV-CPU HDS §§6.4, 9.1 and 10.

Models instruction effects at retirement, not cycle timing or IRQ eligibility.
The environment supplies an admitted interrupt and the completed APB response.
"""

from dataclasses import dataclass, field

WORD = 0xffffffff
MSTATUS, MIE, MTVEC, MSCRATCH, MEPC, MCAUSE, MTVAL, MIP = (
    0x300, 0x304, 0x305, 0x340, 0x341, 0x342, 0x343, 0x344
)
MIE_BIT, MPIE_BIT, MPP_MASK = 0x8, 0x80, 0x1800

# mask, match and architecturally present register fields, from HDS §9.1.
ENCODINGS = (
    ("LUI", 0x7f, 0x37, "d"),
    ("ADDI", 0x707f, 0x13, "da"),
    ("LW", 0x707f, 0x2003, "da"),
    ("SW", 0x707f, 0x2023, "ab"),
    ("BEQ", 0x707f, 0x63, "ab"),
    ("BNE", 0x707f, 0x1063, "ab"),
    ("JAL", 0x7f, 0x6f, "d"),
    ("JALR", 0x707f, 0x67, "da"),
    ("BSETI", 0xfe00707f, 0x28001013, "da"),
    ("BCLRI", 0xfe00707f, 0x48001013, "da"),
    ("BEXTI", 0xfe00707f, 0x48005013, "da"),
    ("CSRRW", 0x707f, 0x1073, "da"),
    ("CSRRS", 0x707f, 0x2073, "da"),
    ("CSRRC", 0x707f, 0x3073, "da"),
    ("MRET", WORD, 0x30200073, ""),
    ("WFI", WORD, 0x10500073, ""),
)


def signed(value, bits):
    sign = 1 << (bits - 1)
    return (value ^ sign) - sign


def decode(word):
    registers = {"d": (word >> 7) & 31, "a": (word >> 15) & 31, "b": (word >> 20) & 31}
    for name, mask, value, used in ENCODINGS:
        if word & mask == value:
            return name if all(registers[k] < 16 for k in used) else None
    return None


@dataclass(frozen=True)
class Effect:
    pc: int
    next_pc: int
    operation: str
    retired: bool
    register_write: tuple[int, int] | None = None
    bus_command: tuple[bool, int, int | None] | None = None
    trap_cause: int | None = None


@dataclass
class CPU:
    pc: int = 0x1000
    vector: int = 0x100
    irq_sources: int = 5
    registers: list[int] = field(default_factory=lambda: [0] * 16)
    csr: dict[int, int] = field(init=False)
    halted: bool = False
    parked: bool = False

    def __post_init__(self):
        self.csr = dict.fromkeys((MSTATUS, MIE, MTVEC, MSCRATCH, MEPC, MCAUSE, MTVAL, MIP), 0)
        self.csr.update({MTVEC: self.vector, MSTATUS: MPP_MASK})

    def _trap(self, cause, value=0, irq=False):
        old_pc = self.pc
        self.csr[MEPC] = old_pc
        self.csr[MCAUSE] = cause | (1 << 31 if irq else 0)
        self.csr[MTVAL] = value
        self.csr[MSTATUS] = MPP_MASK | (MPIE_BIT if self.csr[MSTATUS] & MIE_BIT else 0)
        base = self.csr[MTVEC] & ~3
        self.pc = (base + (4*cause if irq and self.csr[MTVEC] & 1 else 0)) & WORD
        self.parked = False
        return Effect(old_pc, self.pc, "IRQ" if irq else "TRAP", False, trap_cause=self.csr[MCAUSE])

    def admit_irq(self, cause):
        if self.halted or not 16 <= cause < 16 + self.irq_sources:
            raise ValueError("Interrupt is outside the predictor's admitted event contract")
        return self._trap(cause, irq=True)

    def fetch_fault(self):
        return self._trap(0 if self.pc & 3 else 1, self.pc)

    def wake(self):
        self.parked = False

    def step(self, word, apb_read=None, apb_error=False):
        if self.halted or self.parked:
            raise ValueError("No instruction may retire while halted or parked")
        if self.pc & 3:
            return self.fetch_fault()
        word &= WORD
        op = decode(word)
        if op is None:
            return self._trap(2, word)
        old_pc = self.pc
        next_pc = (old_pc + 4) & WORD
        rd, rs1, rs2 = (word >> 7) & 31, (word >> 15) & 31, (word >> 20) & 31
        # Unused encoding fields can exceed x15 (e.g. an immediate index).
        a = self.registers[rs1] if rs1 < 16 else 0
        b = self.registers[rs2] if rs2 < 16 else 0
        imm = signed(word >> 20, 12)
        data, bus = None, None
        if op == "LUI":
            data = word & 0xfffff000
        elif op == "ADDI":
            data = a + imm
        elif op in ("BSETI", "BCLRI", "BEXTI"):
            bit = 1 << rs2
            data = {"BSETI": a | bit, "BCLRI": a & ~bit, "BEXTI": int(bool(a & bit))}[op]
        elif op in ("LW", "SW"):
            store = op == "SW"
            offset = signed(((word >> 25) << 5) | rd, 12) if store else imm
            addr = (a + offset) & WORD
            if addr & 3:
                return self._trap(6 if store else 4, addr)
            bus = (store, addr, b if store else None)
            if apb_error:
                self.halted = True
                return Effect(old_pc, old_pc, op, False, bus_command=bus)
            if not store:
                if apb_read is None:
                    raise ValueError("LW requires the supplied response value")
                data = apb_read
        elif op in ("BEQ", "BNE", "JAL", "JALR"):
            taken = True
            if op == "JALR":
                target = ((a + imm) & WORD) & ~1
            elif op == "JAL":
                offset = ((word >> 31) << 20) | (word & 0xff000) | ((word >> 9) & 0x800) | ((word >> 20) & 0x7fe)
                target = (old_pc + signed(offset, 21)) & WORD
            else:
                offset = ((word >> 31) << 12) | ((word & 0x80) << 4) | ((word >> 20) & 0x7e0) | ((word >> 7) & 0x1e)
                target = (old_pc + signed(offset, 13)) & WORD
                taken = (a == b) == (op == "BEQ")
            if taken and target & 3:
                return self._trap(0, target)
            if taken:
                next_pc = target
            if op in ("JAL", "JALR"):
                data = (old_pc + 4) & WORD
        elif op in ("CSRRW", "CSRRS", "CSRRC"):
            number = word >> 20
            if number not in self.csr:
                return self._trap(2, word)
            data = self.csr[number]
            if op == "CSRRW" or rs1 != 0:
                value = {"CSRRW": a, "CSRRS": data | a, "CSRRC": data & ~a}[op]
                if number == MSTATUS:
                    value = MPP_MASK | (value & (MIE_BIT | MPIE_BIT))
                elif number == MIE:
                    value &= ((1 << self.irq_sources) - 1) << 16
                elif number == MTVEC and value & 3 not in (0, 1):
                    raise ValueError("Reserved mtvec modes are outside the qualified model scope")
                elif number == MEPC:
                    value &= ~3
                elif number == MIP:
                    raise ValueError("MIP write policy is outside the qualified model scope")
                self.csr[number] = value & WORD
        elif op == "MRET":
            next_pc = self.csr[MEPC]
            self.csr[MSTATUS] = MPP_MASK | MPIE_BIT | (MIE_BIT if self.csr[MSTATUS] & MPIE_BIT else 0)
        elif op == "WFI":
            self.parked = True
        register_write = None
        if data is not None and rd:
            self.registers[rd] = data & WORD
            register_write = (rd, data & WORD)
        self.pc = next_pc
        return Effect(old_pc, next_pc, op, True, register_write, bus)
