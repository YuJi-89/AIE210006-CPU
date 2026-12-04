# T3 实验室复现手册

本手册供助教或接手同学在标准 Terasic DE2 上复现 LED 猜数应用。

## 1. 所需环境

- Quartus II 13.0 SP1
- Cyclone II 器件支持
- USB-Blaster 驱动
- 标准 Terasic DE2，FPGA 为 `EP2C35F672C6`
- 本仓库完整目录，不能单独移动 `board/quartus` 或 `programs/app.hex`

## 2. 工程入口

在 Quartus 中打开：

```text
board/quartus/t3_de2.qpf
```

工程应自动读取同目录的 `t3_de2.qsf` 和 `t3_de2.sdc`。

编译前核对：

| 项目 | 期望值 |
|---|---|
| Family | Cyclone II |
| Device | EP2C35F672C6 |
| Top-level entity | `de2_board_top` |
| Clock | `CLOCK_50`，50 MHz |
| Program file | `../../programs/app.hex` |

## 3. 编译

1. 选择 `Processing` 菜单中的 `Start Compilation`。
2. 等待 Analysis & Synthesis、Fitter、Assembler 和 TimeQuest 全部结束。
3. 确认没有 Error。
4. 打开 Compilation Report，记录逻辑资源使用情况。
5. 打开 TimeQuest Timing Analyzer 的 Setup Summary，检查 `CLOCK_50` 约束结果。
6. 确认生成：

```text
board/quartus/output_files/t3_de2.sof
```

如果 Quartus 报告找不到 `app.hex`，确认仓库目录没有被拆散，并检查 `board/de2_board_top.v` 中的路径 `../../programs/app.hex`。

## 4. 下载

1. 给 DE2 接通电源和 USB-Blaster。
2. 将板上的 RUN/PROG 开关拨到 RUN。
3. 打开 `Tools` 下的 `Programmer`。
4. 点击 `Hardware Setup` 并选择 USB-Blaster。
5. Mode 选择 JTAG。
6. 加载 `output_files/t3_de2.sof`。
7. 勾选 `Program/Configure`。
8. 点击 `Start`，等待进度达到 100%。

## 5. 板上接口

| 板上器件 | 用途 |
|---|---|
| `SW[4:0]` | 输入 0 至 31 的猜测值 |
| `KEY0` | 低有效复位，按下复位 |
| `LEDG[0]` | 猜小，输出 `001` |
| `LEDG[1]` | 猜中，输出 `010` |
| `LEDG[2]` | 猜大，输出 `100` |

每次改变拨码开关后等待约一秒，CPU 会重新读取输入并更新 LED。

## 6. 三项现场验收

### 用例一 正常操作

1. 按住 `KEY0`，把 `SW[4:0]` 设置为十进制 3，也就是 `00011`。
2. 松开 `KEY0`。
3. 等待 LED 更新。

预期只有 `LEDG[0]` 点亮，输出为 `001`。

### 用例二 边界情况

1. 不复位，把 `SW[4:0]` 改为十进制 7，也就是 `00111`。
2. 等待 LED 更新。

预期只有 `LEDG[1]` 点亮，输出为 `010`。

### 用例三 重复操作与复位

1. 把 `SW[4:0]` 改为十进制 12，也就是 `01100`。
2. 等待 `LEDG[2]` 点亮，输出为 `100`。
3. 再把输入改为十进制 3，等待输出回到 `001`。
4. 按住 `KEY0`，确认三个 LED 清零。
5. 松开 `KEY0`，确认 CPU 重新开始运行并恢复与当前输入对应的结果。

## 7. 工作原理说明

CPU 执行 `programs/app.s`。程序通过 `lw` 从数据地址 `0x100` 读取 `SW[4:0]`，使用 `slt`、`bne` 和 `beq` 与常量 7 比较，再通过 `sw` 向 `0x104` 写入 1、2 或 4。`board/dmem_mmio.v` 只负责地址译码和连接外设，比较逻辑由 CPU 中的汇编程序完成。

仿真证据位于 `docs/evidence`。终端日志证明五项自动检查全部通过，完整波形证明输入和输出随程序执行正确变化。

## 8. 现场需保存的证据

- Quartus 编译成功窗口
- Compilation Report 中的器件和资源摘要
- TimeQuest 时序结果
- Programmer 下载达到 100%
- 输入 3、7、12 时的板上 LED 现象
