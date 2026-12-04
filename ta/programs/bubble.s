# T2 冒泡排序（只使用项目规定的 12 条指令）
#
# 数据 RAM 约定：
#   0x020 .. 0x03C  8 个 32 位有符号整数，原地排成升序
#   0x0FC           完成字，排序结束后写入 1
#
# 寄存器用途：
#   x10 数组首地址    x11 元素个数 n      x14 常数 1
#   x5  本轮比较次数  x6  下标 j          x12 本轮是否发生过交换
#   x13 &a[j]         x7  a[j]            x8  a[j+1]
#   x9  比较结果

        .text
start:  addi x10, x0, 0x20      # base = 0x020
        addi x11, x0, 8         # n = 8
        addi x14, x0, 1         # 常数 1
        sub  x5, x11, x14       # 第一轮比较 n-1 次

outer:  beq  x5, x0, finish     # 没有可比较的元素对，结束
        addi x6, x0, 0          # j = 0
        addi x12, x0, 0         # swapped = 0

inner:  add  x13, x6, x6        # j * 2
        add  x13, x13, x13      # j * 4
        add  x13, x13, x10      # x13 = &a[j]
        lw   x7, 0(x13)         # a[j]
        lw   x8, 4(x13)         # a[j+1]
        slt  x9, x8, x7         # a[j+1] < a[j]（有符号）时 x9 = 1
        beq  x9, x0, next       # 顺序正确，不交换
        sw   x8, 0(x13)
        sw   x7, 4(x13)
        or   x12, x12, x9       # swapped = 1

next:   addi x6, x6, 1          # j = j + 1
        bne  x6, x5, inner      # 本轮还没比完

        beq  x12, x0, finish    # 整轮没有交换，已经有序
        sub  x5, x5, x14        # 下一轮少比较一次
        jal  x0, outer

finish: sw   x14, 0xFC(x0)      # 完成字 = 1
done:   jal  x0, done           # 停在这里
