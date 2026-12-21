# 32 位单周期 RISC-V CPU 与 DE2 猜数程序

计算机系统基础（AIE210006.02）第 4 组 · [课程报告](report.pdf) · [T3 实板演示视频](docs/evidence/T3-DE2-demo.mp4) · [下载原视频](https://github.com/YuJi-89/AIE210006-CPU/raw/refs/heads/main/docs/evidence/T3-DE2-demo.mp4) · [实验室操作手册](LAB-RUNBOOK.md)

我们用 Verilog-2001 实现了 12 条 RV32I 指令，用冒泡排序检验整机，再由同一颗 CPU 在 DE2 上运行 LED 猜数程序。部件、整机、应用仿真和助教公开测试均已通过。Quartus 全编译和建立、保持时间检查通过，三项板上操作与预期一致。

| 成员 | 分工 |
| --- | --- |
| 倪菲阳 | ALU、寄存器堆、立即数生成器与部件测试 |
| 吕彦宏 | CPU 控制逻辑、数据通路与冒泡排序验证 |
| 洪苏睿 | 猜数汇编程序、存储器、外设与板级工程 |
| 刘紫盈 | 项目报告、测试汇总与提交检查 |

## 运行仿真

完整解压项目，在包含 `rtl.f` 的目录打开 PowerShell。安装 Icarus Verilog，将其 `bin` 目录加入 `PATH`。在同一终端依次运行以下命令。

```powershell
Get-Command iverilog, vvp
.\sim\run_t1.ps1
.\sim\run_t2.ps1
.\sim\run_t3.ps1
.\ta\run_tests.ps1
```

前三个脚本分别运行部件、整机和猜数程序的自测。它们也支持用 `-IcarusBin` 传入工具目录。助教脚本直接从 `PATH` 查找工具。macOS 或 Linux 下可用 `bash ta/run_tests.sh` 运行公开测试。

| 测试 | 复核结果 |
| --- | --- |
| [T1 部件](docs/T1-test.log) | ALU 23 组向量、寄存器堆 74 次三端口观察、立即数生成器 16697 组向量均通过 |
| [T2 整机](docs/T2-test.log) | 12 条指令、复位与暂停、分支和后向跳转均通过。五组自编排序用时 253、285、229、229、229 个有效周期 |
| [T3 应用](docs/T3-integration-test.log) | 输入 3、7、12、3 时，LED 依次为 `001`、`010`、`100`、`001`，复位时为 `000` |
| [助教公开测试](docs/TA-public-test.log) | 部件 20/20，指令 12/12，复位与暂停 5/5，排序 5/5。五组排序用时 294、384、72、327、294 个有效周期 |

脚本按 Verilog-2001（`-g2001`）编译。T3 自测生成 `build/t3-test.log` 和 `build/t3_app.vcd`，公开测试日志保存在 `ta/build/`。可用 GTKWave 打开 VCD，也可直接查看[输入输出和写入波形](docs/evidence/README.md)。

## CPU 接口与排序

[rtl.f](rtl.f) 列出 T1、T2 所需的四个源文件。仿真顶层为 [cpu](rtl/cpu.v)，指令和数据存储器由测试平台或板级模块提供。

- CPU 支持 `add`、`sub`、`and`、`or`、`slt`、`addi`、`lw`、`sw`、`beq`、`bne`、`jal`、`lui`。指令与数据分别按字节编址，顺序执行时 PC 加 4。
- 指令和数据均为组合读，数据写入在上升沿生效。`dbg_pc` 给出当前 PC，`dbg_data` 给出 `dbg_addr` 选中的寄存器值。
- `rst=1` 时，PC 和寄存器堆在上升沿清零。复位优先于暂停。`rst=0` 且 `en=0` 时，PC 和寄存器保持原值。暂停或复位期间 `dmem_we=0`。

排序程序原地排列从 `0x020` 到 `0x03C` 的 8 个有符号 32 位整数。测试只允许写这 8 个字对齐地址和完成字 `0x0FC`。程序向完成字写入 `0x00000001` 后，测试平台核对升序结果。每组上限为 5000 个有效周期，只计 `rst=0` 且 `en=1` 的上升沿。

## LED 猜数与外设地址

[汇编程序](programs/app.s)将答案设为 7。[机器码](programs/app.hex)共 15 条，从指令地址 0 开始装入。CPU 每轮用 `lw` 读取开关，用 `slt`、`bne` 和 `beq` 判断大小，再用 `sw` 更新 LED，执行 `jal x0, loop` 返回循环开头。

| 数据字节地址 | 操作 | 用途 |
| --- | --- | --- |
| `0x000` 至 `0x0FC` | `lw`、`sw` | 64 字 RAM，按 4 字节对齐 |
| `0x100` | `lw` | 读 `SW[4:0]`，高 27 位补零 |
| `0x104` | `sw` | 将写入值的低三位送到 `LEDG[2:0]` |

以输入 7 为例，CPU 读到 7 后转入 `equal`，向 `0x104` 写入 2。可在[局部波形](docs/evidence/03-mmio-write-detail.png)中核对写请求、地址和数据，此时只有 `LEDG[1]` 点亮。

## 编译与下载

1. 在装有 Cyclone II 器件支持和 USB-Blaster 驱动的电脑上，用 Quartus II 13.0 SP1 打开 [t3_de2.qpf](board/quartus/t3_de2.qpf)。顶层为 `de2_board_top`，器件为 `EP2C35F672C6`。工程从 `board/quartus/` 通过 `../../programs/app.hex` 读取机器码，解压后请保留原目录结构。
2. 选择 **Processing → Start Compilation**。检查编译报告中的器件、资源用量和错误信息，在 TimeQuest 中查看 Setup 和 Hold 摘要。[时钟约束](board/quartus/t3_de2.sdc)为 `CLOCK_50` 指定 20 ns 周期。板级计数器每 2²¹ 个时钟周期使能 CPU 一次。
3. 接通 DE2 电源，连接 USB-Blaster，将板上的 **RUN/PROG** 开关拨到 **RUN**。
4. 打开 **Tools → Programmer**，在 **Hardware Setup** 中选择 **USB-Blaster**，模式选 **JTAG**。加载本次编译生成的 `t3_de2.sof`，勾选 **Program/Configure**，点击 **Start**，等待进度达到 100%。

## DE2 三项操作

输入按 `SW[4:0]` 排列，输出按 `LEDG[2:0]` 排列，1 表示灯亮。每次拨动开关后保持约一秒，等程序读入新值再观察。

| 用例 | 操作 | 板上结果 |
| --- | --- | --- |
| 正常输入 | 按住 `KEY0`，将开关设为 `00011`（3），松开按键 | `001`，只有 `LEDG[0]` 亮，表示猜小 |
| 边界输入 | 直接改为 `00111`（7） | `010`，只有 `LEDG[1]` 亮，表示猜中 |
| 重复操作与复位 | 改为 `01100`（12），观察后调回 `00011`（3），再按住并松开 `KEY0` | 先显示 `100`（猜大），再回到 `001`。按住时三灯全灭，松开后重新显示 `001` |
