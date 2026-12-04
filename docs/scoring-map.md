# T3 评分点对应表

| 评分项 | 对应实现 | 复现方法与证据 |
|---|---|---|
| CPU 执行主要逻辑 | `programs/app.s`、`programs/app.hex` | 汇编使用 `lw`、`slt`、`beq`、`bne`、`sw` 和 `jal` 完成读取、比较与输出 |
| 外设输入读取 | `board/dmem_mmio.v` 中的 `0x100` | 波形观察 `dmem_addr=0x100`，CPU 执行 `lw` 取得开关低五位 |
| 外设输出更新 | `board/dmem_mmio.v` 中的 `0x104` | 波形观察 `dmem_addr=0x104`、`dmem_we=1` 和写入数据 1、2、4 |
| 正常功能 | 输入 3 | `LEDG[2:0]=001` |
| 边界情况 | 输入 7 | `LEDG[2:0]=010` |
| 重复与复位 | 输入 12 后改为 3，再按 `KEY0` | 输出依次为 `100`、`001`、`000` |
| 可重复仿真 | `sim/run_t3.ps1`、`sim/tb_t3_app.v` | 在仓库根目录运行脚本，最后显示总 PASS |
| 波形和日志 | `docs/evidence` | 自动测试截图、完整波形和外设写入局部波形 |
| Quartus 工程 | `board/quartus/t3_de2.qpf`、`.qsf`、`.sdc` | 按 `LAB-RUNBOOK.md` 打开并编译 |
| 助教复现 | `LAB-RUNBOOK.md` | 按编译、下载和三项验收步骤操作 |
