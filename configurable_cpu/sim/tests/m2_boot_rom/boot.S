    .option norvc
    .option norelax

    .section .vectors, "ax", @progbits
trap_entry:
    jal     x0, park

    .section .text.start, "ax", @progbits
    .globl _start
_start:
    lui     x5, 0x10000
    addi    x6, x0, 1
    sw      x6, 0(x5)          # BOOT_ENABLE
    lw      x7, 4(x5)          # BOOT_ACK
    bne     x7, x6, park
    sw      x6, 8(x5)          # BOOT_DONE
park:
    wfi
    jal     x0, park
