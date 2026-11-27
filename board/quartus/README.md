# Quartus DE2 工程

课程 PDF 的链接指向标准 Terasic DE2 资源页。工程已按 Cyclone II `EP2C35F672C6`、50 MHz 时钟和官方引脚表填写正式约束。

在实验室执行以下步骤。

1. 用 Quartus II 13.0 SP1 打开 `t3_de2.qpf`。
2. 确认顶层为 `de2_board_top`，器件为 `EP2C35F672C6`。
3. 确认 `../../programs/app.hex` 能被工程读取。
4. 执行全编译，检查错误、警告、资源使用和时序报告。
5. 生成 `.sof` 后通过 USB-Blaster 下载。
6. 按下 `KEY0` 复位，使用 `SW[4:0]` 输入数字，观察 `LEDG[2:0]`。
7. 执行三项验收并保存板上现象。

Quartus 正式使用 `t3_de2.qsf` 和 `t3_de2.sdc`。
