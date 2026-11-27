# Quartus 工程骨架

本目录已经提供 Quartus II 13.0 工程文件和约束模板。模板没有填写器件料号或物理引脚，避免在板卡信息不足时固化错误配置。

老师公布资料后执行以下步骤。

1. 将 `t3_de2.qsf.template` 复制为 `t3_de2.qsf`。
2. 填写准确的 Cyclone II 器件完整料号。
3. 按实验室顶层模板新增物理包装模块，并把它设为 `TOP_LEVEL_ENTITY`。
4. 把物理时钟、复位、运行使能、五个开关和三个 LED 连接到 `de2_top` 的逻辑端口。
5. 填写所有经过核对的 `set_location_assignment` 和 I/O 标准。
6. 将 `t3_de2.sdc.template` 复制为 `t3_de2.sdc`，填写实际时钟周期和端口名。
7. 在工程设置中确认 `programs/app.hex` 能被找到。
8. 执行全编译，检查错误、警告、资源使用和时序报告。
9. 生成 `.sof` 后通过 USB-Blaster 下载并执行三项验收。

不要直接把模板扩展名改成 `.qsf` 后提交。占位符存在时 Quartus 无法正确完成工程编译。
