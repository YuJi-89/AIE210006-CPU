# AIE210006-CPU
32-bit single-cycle RISC-V CPU course project implemented in Verilog-2001.
## 参考组织形式
```
AIE210006-CPU/
│
├── rtl/
│   ├── alu.v
│   ├── regfile.v
│   ├── imm_gen.v
│   └── cpu.v
│
├── sim/
│   ├── tb_alu.v
│   ├── tb_regfile.v
│   ├── tb_imm_gen.v
│   └── tb_cpu.v
│
├── programs/
│   ├── app.s
│   └── app.hex
│
├── board/
│   ├── de2_top.v
│   ├── imem.v
│   ├── dmem.v
│   └── quartus/
│
├── docs/
│   └── datapath.png
│
├── rtl.f
├── .gitignore
├── README.md
└── report.pdf
```
