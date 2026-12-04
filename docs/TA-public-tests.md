# 助教公开测试记录

- 日期：2026-12-04
- 测试包：CPU_public_tests-2.zip
- ZIP SHA-256：94F80B222AA16DF2A730E1296F23D8E968C4DA9367CAEFC8956F3A7C74DDC2B4
- 文件完整性：ta/ 的 11 个文件与 ZIP 逐文件 SHA-256 一致，未修改助教测试。
- 被测版本：main 提交 ffd9ca6；验证分支 validation/public-tests 只新增原始 ta/ 与文档。
- 工具：Icarus Verilog 12.0 (devel)，Verilog-2001（-g2001）。
- 运行方式：仓库根目录下执行 ta/run_tests.ps1，确保 iverilog 和 vvp 在 PATH。脚本退出码 0。完整控制台输出见 [TA-public-test.log](TA-public-test.log)。

| 公开测试项 | 通过数 |
| --- | ---: |
| T1 ALU、寄存器堆、立即数生成器 | 20 / 20 |
| T2 12 条指令 | 12 / 12 |
| T2 复位与暂停 | 5 / 5 |
| T2 冒泡排序 | 5 / 5 |

排序五组有效周期分别为 294、384、72、327、294，均小于课程的 5,000 周期上限。测试平台的完整运行日志由脚本写入 ta/build/；该目录是生成物，不纳入版本控制。手动运行排序测试时可能出现 readmemh 文件字数少于存储器容量的提示，助教 README 已注明可忽略。

这只证明当前公开测试通过。隐藏测试、Quartus 编译和实体 DE2 演示仍需另行完成。此轮未修改 CPU RTL。