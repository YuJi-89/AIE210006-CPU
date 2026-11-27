# T3: compare SW[4:0] with 7 and drive three status LEDs.
# MMIO 0x100: read-only switch input, low five bits used.
# MMIO 0x104: write-only LED output: 1=less, 2=equal, 4=greater.
        .text
        .globl _start
_start:
        addi x1, x0, 256
        addi x4, x0, 7
loop:
        lw   x3, 0(x1)
        slt  x5, x3, x4
        bne  x5, x0, less
        beq  x3, x4, equal
greater:
        addi x6, x0, 4
        sw   x6, 4(x1)
        jal  x0, loop
less:
        addi x6, x0, 1
        sw   x6, 4(x1)
        jal  x0, loop
equal:
        addi x6, x0, 2
        sw   x6, 4(x1)
        jal  x0, loop
