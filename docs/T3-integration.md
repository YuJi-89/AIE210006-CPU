# T3 与 T1/T2 集成记录

## 来源与保留范围

本分支从已验证的 `t2-cpu` 提交 `8c9e63b` 创建。T3 文件取自 `t3-application` 提交 `bed2a7f`：`programs/`、`board/`、T3 测试与 T3 文档。原有 `rtl/`、`rtl.f`、T1/T2 测试与日志保持原样；主 `README.md` 保留原有内容并追加 T3 集成说明。T3 的板级顶层通过原 `cpu` 固定接口连接指令 ROM、数据 RAM 与外设。

修复 `sim/tb_t3_app.v`：用 `$fatal(1,...)` 终止失败用例，使 `sim/run_t3.ps1` 返回失败状态。临时将第一个 LED 期望值改错后，测试输出 `FAIL` 和 `FATAL`，运行脚本报 `T3 simulation failed`；恢复原测试后再次通过。

## 仿真

在仓库根目录依次运行 `sim/run_t1.ps1`、`sim/run_t2.ps1`、`sim/run_t3.ps1`，均传入本机 Icarus Verilog `bin` 目录。使用 Icarus Verilog 12.0 (devel) 与 `-g2001`；完整实际输出见 [T3-integration-test.log](T3-integration-test.log)。

T1 三个部件测试、T2 基础与 12 指令测试、五组自编排序测试，以及 T3 的输入 3、7、12、重复输入 3、复位清零测试全部通过。 另外，逐行检查 `programs/app.hex` 的 15 个机器码均为课程允许的合法指令；与 `t2-cpu` 比较，T1/T2 RTL、`rtl.f` 与原测试文件均未改变。T3 编译时 Icarus 报告 `dmem_mmio.v` 的组合读取对 RAM 的全部 64 个字敏感；这是编译警告，仿真通过，仍须在 Quartus 综合时核对资源和时序。

## 未完成的验收

助教排序机器码与独立验收脚本尚未发放。Quartus II 13.0 SP1 全编译、时序检查、生成 `.sof`、USB-Blaster 下载及实体 DE2 演示均尚未实测。集成结果已合并至 `main` 并通过 T1/T2/T3 回归。正式验收和组员复核仍须完成。