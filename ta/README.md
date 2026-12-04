# AIE210006.02 CPU 项目：公开测试包

本文件夹是助教发布的 T1、T2 **公开测试**，包含测试平台、冒泡排序机器码和一键运行脚本。用它在本机检查 `alu`、`regfile`、`imm_gen` 和 `cpu` 是否符合作业说明第 3、4 节的接口与行为。

## 1. 内容

| 文件 | 用途 |
|---|---|
| `tb/ta_tb_alu.v` | T1：ALU，7 项 |
| `tb/ta_tb_regfile.v` | T1：寄存器堆，7 项 |
| `tb/ta_tb_imm_gen.v` | T1：立即数生成器，6 项 |
| `tb/ta_tb_cpu.v` | T2：12 条指令各 1 项，复位与暂停 5 项 |
| `tb/ta_tb_bubble.v` | T2：冒泡排序，5 个用例 |
| `programs/bubble.hex` | T2 冒泡排序机器码，`ta_tb_bubble` 会读取它 |
| `programs/bubble.s` | 上面机器码对应的汇编源码，供参考 |
| `run_tests.bat` / `run_tests.ps1` | Windows 一键运行脚本 |
| `run_tests.sh` | macOS / Linux 一键运行脚本 |

## 2. 放在哪里

把整个 `ta/` 文件夹放进你们的提交包根目录，和 `rtl.f` 同级：

```
CPU_G07/                ← 提交包根目录
├── rtl.f               ← 列出 T1、T2 所需的 RTL，路径相对于本目录
├── rtl/
│   ├── alu.v
│   ├── regfile.v
│   ├── imm_gen.v
│   ├── cpu.v
│   └── ...
├── sim/                ← 你们自己的测试平台
└── ta/                 ← 本文件夹
    ├── run_tests.bat
    ├── tb/
    └── programs/
```

`rtl.f` 每行写一个源文件，例如：

```
rtl/alu.v
rtl/regfile.v
rtl/imm_gen.v
rtl/control.v
rtl/cpu.v
```

注意：

- `rtl.f` **只列出你们自己的 RTL**，不要把 `ta/` 下的测试平台写进去。
- 你们的模块名**不能以 `ta_` 开头**，这个前缀保留给助教测试平台。
- 源码必须能用 Icarus Verilog 按 Verilog-2001（`-g2001`）编译，不能依赖 Quartus IP 或厂商仿真库。

## 3. 安装 Icarus Verilog

**Windows**：打开 [Icarus Verilog 安装说明](https://steveicarus.github.io/iverilog/usage/installation.html)，在 Windows 一节找到预编译安装包，下载 64 位版本并运行安装。

- 安装路径不要带空格和中文，例如 `D:\iverilog`。
- 勾选 **Add executable folder(s) to the user PATH**。
- 建议一起安装 GTKWave，用来看波形。
- 装好后**重新打开**命令行窗口，运行 `iverilog -V`，能看到版本号就说明装好了。

**macOS**：`brew install icarus-verilog`

**Linux（Debian / Ubuntu）**：`sudo apt install iverilog`

## 4. 运行

### Windows

最简单的方法：**双击 `ta\run_tests.bat`**。

也可以在 PowerShell 里运行，位置不限：

```powershell
powershell -ExecutionPolicy Bypass -File ta\run_tests.ps1
```

可选参数：

| 参数 | 作用 |
|---|---|
| `-Only ta_tb_alu,ta_tb_cpu` | 只运行指定的测试平台 |
| `-Vcd` | 同时生成波形（`ta_tb_cpu`、`ta_tb_bubble`） |
| `-TimeoutSec 120` | 单个测试平台的运行时间上限，默认 60 秒 |
| `-Root 路径` | 提交包根目录不是 `ta\` 的上一级时用 |

`run_tests.bat` 也接受这些参数，例如 `ta\run_tests.bat -Only ta_tb_cpu -Vcd`。

### macOS / Linux

```bash
bash ta/run_tests.sh
```

可选参数：`-o ta_tb_alu`（只运行指定测试平台，可写多个 `-o`）、`--vcd`、`--timeout 120`、`--root 路径`。

## 5. 看懂输出

每个测试平台会依次输出测试项的结果，最后给出汇总：

```
==== ta_tb_cpu ====
  [PASS] instr_addi
  [FAIL] instr_beq (2 mismatches)
      ...                      ← 缩进的行是出错细节：期望值和实际值
  ...

==== 汇总（公开测试） ====
   20 / 20  T1 CPU 部件（ALU、寄存器堆、立即数生成器）
   11 / 12  T2 12 条指令
    5 / 5   T2 复位与暂停
    5 / 5   T2 冒泡排序
```

| 结果 | 含义 |
|---|---|
| `[PASS]` | 该测试项通过 |
| `[FAIL]` | 该测试项有输出与期望不符，下面缩进的行说明了哪里不对 |
| `[未运行]` | 测试平台没能跑到这一项：编译失败、仿真超时或异常退出 |
| `[异常]` | 测试平台运行超时或 `vvp` 异常退出。即使它的测试项都显示 `[PASS]`，也按未通过处理 |

汇总的四行对应作业说明里的评分项。**汇总只统计公开测试**，正式评分还包含隐藏测试，所以公开测试全部通过不代表满分。请用自己的测试平台（放在 `sim/`）覆盖更多情况。

编译产物、完整日志和波形都在 `ta/build/` 下，可以随时删除，提交前建议删掉。

## 6. 手动运行单个测试

不用脚本也可以，在提交包根目录运行：

```sh
iverilog -g2001 -s ta_tb_cpu -o ta_tb_cpu.vvp -f rtl.f ta/tb/ta_tb_cpu.v
vvp ta_tb_cpu.vvp
vvp ta_tb_cpu.vvp +vcd       # 同时生成波形 ta_tb_cpu.vcd，用 GTKWave 打开
```

把 `ta_tb_cpu` 换成其他测试平台的名字即可。`ta_tb_bubble` 默认从 `ta/programs/bubble.hex` 读取机器码，所以要在提交包根目录运行 `vvp`，或者加上 `+hex=路径` 指定。

## 7. 常见问题

**提示找不到 iverilog 或 vvp**
安装时没有加入 PATH，或者装完后没有重新打开窗口。

**提示根目录下没有 rtl.f**
`ta/` 没有放在 `rtl.f` 的同级目录。按第 2 节调整目录结构，或者用 `-Root`（Windows）/ `--root`（macOS、Linux）指定提交包根目录。

**编译失败**
脚本会显示 iverilog 的报错。常见原因：

- `rtl.f` 里的路径写错。路径相对于提交包根目录，不是相对于 `rtl.f` 所在的子目录。
- 模块名或端口名与作业说明第 3、4 节不一致，比如把 `alu_op` 写成 `aluop`，或者把 `imm_gen` 写成 `immgen`。
- 用了 SystemVerilog 语法（`logic`、`always_comb`、`always_ff` 等），`-g2001` 不支持。

**某一项运行超时**
通常是组合逻辑环路（某个信号经过组合逻辑又绕回自己），或者仿真里出现了死循环。

**手动运行 ta_tb_bubble 时出现 `Not enough words in the file` 警告**
可以忽略。指令存储器有 1024 个字，机器码只有二十几行，测试平台会把剩下的位置填成 `jal x0, 0`。一键脚本已经把这条警告隐去了。

**提示 rtl.f 列出了 ta/…，或有以 ta_ 开头的模块名**
按第 2 节的注意事项修改。这只是警告，脚本仍会继续运行。

**双击 run_tests.bat 提示无法运行脚本**
确认 `run_tests.bat` 和 `run_tests.ps1` 在同一个文件夹里。也可以在 PowerShell 中按第 4 节的命令手动运行。

## 8. 注意

- 请**不要修改** `ta/` 下的文件。修改后在本机能通过，不代表验收时能通过。
- 公开测试只用 12 条指令的合法编码。遇到其他编码时 CPU 怎么表现，作业不作要求。
- 有问题请联系助教。
