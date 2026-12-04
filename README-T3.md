# T3 自选应用与上板

> 实验室完整复现步骤见 [LAB-RUNBOOK.md](LAB-RUNBOOK.md)，交接状态见 [HANDOFF.md](HANDOFF.md)，评分点对应见 [docs/scoring-map.md](docs/scoring-map.md)，报告材料见 [docs/T3-report-material.md](docs/T3-report-material.md)，最终清单见 [docs/final-checklist.md](docs/final-checklist.md)，实测截图见 [docs/evidence](docs/evidence/README.md)。

CPU 持续读取 `0x100` 的拨码开关低 5 位，与常量 7 比较，并向 `0x104` 写入 LED 状态：`001` 小于、`010` 等于、`100` 大于。汇编只使用课程规定指令。

如需用 RARS 重新生成机器码，可运行 `java -jar rars.jar a mc CompactTextAtZero dump .text HexText programs/app.hex programs/app.s`，并确认导出文件与仓库版本一致。

## 仿真

在本目录运行 `./sim/run_t3.ps1`。若 Icarus 未加入 PATH，运行 `./sim/run_t3.ps1 -IcarusBin 'C:\path\to\iverilog\bin'`。测试自动检查输入 3、7、12、再次切换到 3，以及复位清零；最后应显示 `PASS: T3 application all checks passed`。

脚本会保存 `build/t3-test.log`，测试平台会生成 `build/t3_app.vcd`。可用 GTKWave 打开 VCD 文件。

## 三项验收

1. 复位后输入 3，LED 为 `001`。
2. 输入 7，LED 为 `010`。
3. 输入 12 后切回 3，LED 依次为 `100`、`001`；再次复位时 LED 清零。

## 上板

1. 从实验室准确的 DE2 手册或助教模板确认器件、时钟、开关、按钮和 LED 引脚及有效电平。
2. 如实验室端口名不同，新增薄包装模块连接 `de2_top`，不要修改 CPU 接口。
3. 在 Quartus II 13.0 SP1 新建工程，加入 `rtl/*.v`、`board/*.v` 和 `programs/app.hex`。
4. 将实际包装模块设为顶层，创建 `.qsf` 并填写已核实的器件和引脚，为实际 CPU 时钟添加约束。
5. 编译、检查时序、生成 `.sof`，用 USB-Blaster/JTAG 下载并执行三项验收。

## 尚待实验室验证

课程 PDF 链接已经提供标准 Terasic DE2 手册与引脚表。仓库已包含 `EP2C35F672C6` 器件设置、标准 DE2 物理顶层、正式 `.qsf` 引脚约束和 50 MHz `.sdc` 时钟约束。尚需在实验室完成 Quartus 实际编译、时序检查、生成 `.sof`、USB-Blaster 下载和实体板运行验证。

## 建议保留的验收证据

1. 终端截图，完整显示五项 `PASS` 和最后的总通过信息。
2. 输入 3 时的波形截图，显示开关值、`dmem_addr=0x100` 的读取过程，以及 `dmem_addr=0x104`、`dmem_we=1`、`dmem_wdata=1` 的输出写入。
3. 输入 7 时的波形截图，显示向 `0x104` 写入 2。
4. 输入 12 后切回 3 的波形截图，显示 LED 从 `100` 更新为 `001`。
5. 复位波形截图，显示复位有效后 PC 和 LED 清零。
6. 在实验室补充 Quartus 编译成功、时序报告和三项板上现象的照片。

波形窗口建议加入 `reset`、`run`、`switches`、`debug_pc`、`dut.dmem_addr`、`dut.dmem_wdata`、`dut.dmem_we` 和 `leds`。截图应保留信号名称、时间刻度和数值，不要只截局部 LED 信号。
