// T2 公开测试：12 条指令、复位与暂停
//
// 在提交包根目录运行（ta/ 与 rtl.f 同级）：
//   iverilog -g2001 -s ta_tb_cpu -o ta_tb_cpu.vvp -f rtl.f ta/tb/ta_tb_cpu.v
//   vvp ta_tb_cpu.vvp
//   vvp ta_tb_cpu.vvp +vcd        同时生成波形 ta_tb_cpu.vcd
//
// 测试平台提供组合读的指令存储器和数据存储器，数据写在 clk 上升沿生效。
// 时钟由测试平台手动翻转：tick 产生一个上升沿，其余时间 clk 保持为 0。
// 每个测试项先复位，再装入一小段程序，执行固定的周期数后通过调试端口核对
// PC、寄存器和数据存储器。程序写在各测试项里，每行注释给出地址和汇编。
`timescale 1ns/1ps

module ta_tb_cpu;

    localparam PARK = 32'h0000006F;         // jal x0, 0，用来填充没有程序的地址

    reg         clk;
    reg         rst;
    reg         en;
    reg  [4:0]  dbg_addr;
    wire [31:0] imem_addr;
    wire [31:0] imem_data;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [31:0] dmem_rdata;
    wire        dmem_we;
    wire [31:0] dbg_pc;
    wire [31:0] dbg_data;

    cpu dut (
        .clk        (clk),
        .rst        (rst),
        .en         (en),
        .imem_data  (imem_data),
        .imem_addr  (imem_addr),
        .dmem_rdata (dmem_rdata),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_we    (dmem_we),
        .dbg_addr   (dbg_addr),
        .dbg_pc     (dbg_pc),
        .dbg_data   (dbg_data)
    );

    // ---------------- 存储器模型 ----------------
    reg [31:0] imem [0:1023];               // 指令空间 0x000 .. 0xFFC
    reg [31:0] dmem [0:255];                // 数据空间 0x000 .. 0x3FC
    integer    we_count;                    // 本测试项内发生的数据写入次数

    assign imem_data  = imem[imem_addr[11:2]];
    assign dmem_rdata = dmem[dmem_addr[9:2]];

    always @(posedge clk) begin
        if (dmem_we === 1'b1) begin
            dmem[dmem_addr[9:2]] <= dmem_wdata;
            we_count = we_count + 1;
        end
    end

    // ---------------- 指令编码 ----------------
    // 参数顺序与汇编写法一致；分支和跳转的最后一个参数是相对当前指令的偏移。
    function [31:0] rv_add;
        input [4:0] rd;
        input [4:0] rs1;
        input [4:0] rs2;
        begin
            rv_add = {7'h00, rs2, rs1, 3'h0, rd, 7'h33};
        end
    endfunction

    function [31:0] rv_sub;
        input [4:0] rd;
        input [4:0] rs1;
        input [4:0] rs2;
        begin
            rv_sub = {7'h20, rs2, rs1, 3'h0, rd, 7'h33};
        end
    endfunction

    function [31:0] rv_and;
        input [4:0] rd;
        input [4:0] rs1;
        input [4:0] rs2;
        begin
            rv_and = {7'h00, rs2, rs1, 3'h7, rd, 7'h33};
        end
    endfunction

    function [31:0] rv_or;
        input [4:0] rd;
        input [4:0] rs1;
        input [4:0] rs2;
        begin
            rv_or = {7'h00, rs2, rs1, 3'h6, rd, 7'h33};
        end
    endfunction

    function [31:0] rv_slt;
        input [4:0] rd;
        input [4:0] rs1;
        input [4:0] rs2;
        begin
            rv_slt = {7'h00, rs2, rs1, 3'h2, rd, 7'h33};
        end
    endfunction

    function [31:0] rv_addi;                // addi rd, rs1, imm
        input [4:0]  rd;
        input [4:0]  rs1;
        input [11:0] imm;
        begin
            rv_addi = {imm, rs1, 3'h0, rd, 7'h13};
        end
    endfunction

    function [31:0] rv_lw;                  // lw rd, imm(rs1)
        input [4:0]  rd;
        input [11:0] imm;
        input [4:0]  rs1;
        begin
            rv_lw = {imm, rs1, 3'h2, rd, 7'h03};
        end
    endfunction

    function [31:0] rv_sw;                  // sw rs2, imm(rs1)
        input [4:0]  rs2;
        input [11:0] imm;
        input [4:0]  rs1;
        begin
            rv_sw = {imm[11:5], rs2, rs1, 3'h2, imm[4:0], 7'h23};
        end
    endfunction

    function [31:0] rv_beq;                 // beq rs1, rs2, offset
        input [4:0]  rs1;
        input [4:0]  rs2;
        input [12:0] off;
        begin
            rv_beq = {off[12], off[10:5], rs2, rs1, 3'h0, off[4:1], off[11], 7'h63};
        end
    endfunction

    function [31:0] rv_bne;                 // bne rs1, rs2, offset
        input [4:0]  rs1;
        input [4:0]  rs2;
        input [12:0] off;
        begin
            rv_bne = {off[12], off[10:5], rs2, rs1, 3'h1, off[4:1], off[11], 7'h63};
        end
    endfunction

    function [31:0] rv_jal;                 // jal rd, offset
        input [4:0]  rd;
        input [20:0] off;
        begin
            rv_jal = {off[20], off[10:1], off[11], off[19:12], rd, 7'h6F};
        end
    endfunction

    function [31:0] rv_lui;                 // lui rd, imm20
        input [4:0]  rd;
        input [19:0] imm20;
        begin
            rv_lui = {imm20, rd, 7'h37};
        end
    endfunction

    // ---------------- 测试记账 ----------------
    reg [8*24-1:0] t_name;
    integer t_err;
    integer n_pass_instr;
    integer n_total_instr;
    integer n_pass_ctrl;
    integer n_total_ctrl;
    reg [31:0] load_addr;

    // 一个时钟周期：输入先稳定 5 ns，再给上升沿
    task tick;
        begin
            #5 clk = 1'b1;
            #5 clk = 1'b0;
        end
    endtask

    task run;
        input integer n;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1)
                tick;
        end
    endtask

    // 开始一个测试项：清空程序，复位 CPU，清空数据存储器
    task t_begin;
        input [8*24-1:0] name;
        integer k;
        begin
            t_name    = name;
            t_err     = 0;
            load_addr = 32'd0;
            for (k = 0; k < 1024; k = k + 1)
                imem[k] = PARK;
            dbg_addr = 5'd0;
            en       = 1'b1;
            rst      = 1'b1;
            tick;
            rst      = 1'b0;
            for (k = 0; k < 256; k = k + 1)
                dmem[k] = 32'd0;
            we_count = 0;
        end
    endtask

    // group: 0 表示指令测试，1 表示复位与暂停测试
    task t_end;
        input integer group;
        begin
            if (group == 0) begin
                n_total_instr = n_total_instr + 1;
                if (t_err == 0) n_pass_instr = n_pass_instr + 1;
            end else begin
                n_total_ctrl = n_total_ctrl + 1;
                if (t_err == 0) n_pass_ctrl = n_pass_ctrl + 1;
            end
            if (t_err == 0)
                $display("[PASS] %0s", t_name);
            else
                $display("[FAIL] %0s (%0d mismatches)", t_name, t_err);
        end
    endtask

    // 设置装入地址；p 在当前地址放一条指令，地址加 4
    task org;
        input [31:0] addr;
        begin
            load_addr = addr;
        end
    endtask

    task p;
        input [31:0] word;
        begin
            imem[load_addr[11:2]] = word;
            load_addr = load_addr + 32'd4;
        end
    endtask

    // 预置一个数据字
    task dset;
        input [31:0] addr;
        input [31:0] value;
        begin
            dmem[addr[9:2]] = value;
        end
    endtask

    // ---------------- 核对 ----------------
    task chk_reg;
        input [4:0]  idx;
        input [31:0] want;
        begin
            dbg_addr = idx;
            #1;
            if (dbg_data !== want) begin
                t_err = t_err + 1;
                $display("    x%0d = %h, expected %h", idx, dbg_data, want);
            end
        end
    endtask

    task chk_pc;
        input [31:0] want;
        begin
            #1;
            if (dbg_pc !== want || imem_addr !== want) begin
                t_err = t_err + 1;
                $display("    dbg_pc = %h, imem_addr = %h, expected %h", dbg_pc, imem_addr, want);
            end
        end
    endtask

    task chk_mem;
        input [31:0] addr;
        input [31:0] want;
        begin
            if (dmem[addr[9:2]] !== want) begin
                t_err = t_err + 1;
                $display("    data[0x%h] = %h, expected %h", addr[11:0], dmem[addr[9:2]], want);
            end
        end
    endtask

    // 本测试项到目前为止的数据写入次数
    task chk_writes;
        input integer want;
        begin
            if (we_count !== want) begin
                t_err = t_err + 1;
                $display("    %0d data writes so far, expected %0d", we_count, want);
            end
        end
    endtask

    // dmem_we 当前的电平
    task chk_we;
        input want;
        begin
            #1;
            if (dmem_we !== want) begin
                t_err = t_err + 1;
                $display("    dmem_we = %b at PC = %h (rst=%b en=%b), expected %b",
                         dmem_we, dbg_pc, rst, en, want);
            end
        end
    endtask

    integer i;

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("ta_tb_cpu.vcd");
            $dumpvars(0, ta_tb_cpu);
        end

        clk           = 1'b0;
        rst           = 1'b0;
        en            = 1'b0;
        dbg_addr      = 5'd0;
        we_count      = 0;
        n_pass_instr  = 0;
        n_total_instr = 0;
        n_pass_ctrl   = 0;
        n_total_ctrl  = 0;

        // ============================================================
        // 第一部分：12 条指令
        // ============================================================

        // ---------------- addi ----------------
        t_begin("instr_addi");
        p(rv_addi(1, 0, 5));                    // 00  addi x1, x0, 5
        p(rv_addi(2, 1, -8));                   // 04  addi x2, x1, -8
        p(rv_addi(3, 0, 2047));                 // 08  addi x3, x0, 2047
        p(rv_addi(4, 0, -2048));                // 0C  addi x4, x0, -2048
        p(rv_addi(0, 0, 7));                    // 10  addi x0, x0, 7
        p(rv_addi(4, 4, -1));                   // 14  addi x4, x4, -1
        run(6);
        chk_pc(32'h018);
        chk_reg(1, 32'h00000005);
        chk_reg(2, 32'hFFFFFFFD);
        chk_reg(3, 32'h000007FF);
        chk_reg(4, 32'hFFFFF7FF);
        chk_reg(0, 32'h00000000);
        chk_reg(5, 32'h00000000);
        chk_writes(0);
        t_end(0);

        // ---------------- add ----------------
        t_begin("instr_add");
        p(rv_addi(1, 0, 5));                    // 00  addi x1, x0, 5
        p(rv_addi(2, 0, 7));                    // 04  addi x2, x0, 7
        p(rv_addi(3, 0, -1));                   // 08  addi x3, x0, -1
        p(rv_add(4, 1, 2));                     // 0C  add  x4, x1, x2
        p(rv_add(5, 3, 1));                     // 10  add  x5, x3, x1
        p(rv_add(6, 3, 3));                     // 14  add  x6, x3, x3
        p(rv_add(7, 1, 1));                     // 18  add  x7, x1, x1
        p(rv_add(0, 1, 2));                     // 1C  add  x0, x1, x2
        p(rv_add(1, 1, 2));                     // 20  add  x1, x1, x2
        run(9);
        chk_pc(32'h024);
        chk_reg(4, 32'h0000000C);
        chk_reg(5, 32'h00000004);
        chk_reg(6, 32'hFFFFFFFE);
        chk_reg(7, 32'h0000000A);
        chk_reg(0, 32'h00000000);
        chk_reg(1, 32'h0000000C);
        chk_reg(2, 32'h00000007);
        chk_reg(3, 32'hFFFFFFFF);
        chk_writes(0);
        t_end(0);

        // ---------------- sub ----------------
        t_begin("instr_sub");
        p(rv_addi(1, 0, 5));                    // 00  addi x1, x0, 5
        p(rv_addi(2, 0, 7));                    // 04  addi x2, x0, 7
        p(rv_addi(3, 0, -1));                   // 08  addi x3, x0, -1
        p(rv_sub(4, 1, 2));                     // 0C  sub  x4, x1, x2
        p(rv_sub(5, 2, 1));                     // 10  sub  x5, x2, x1
        p(rv_sub(7, 0, 3));                     // 14  sub  x7, x0, x3
        p(rv_sub(8, 3, 1));                     // 18  sub  x8, x3, x1
        p(rv_sub(2, 2, 1));                     // 1C  sub  x2, x2, x1
        p(rv_sub(1, 1, 1));                     // 20  sub  x1, x1, x1
        run(9);
        chk_pc(32'h024);
        chk_reg(4, 32'hFFFFFFFE);
        chk_reg(5, 32'h00000002);
        chk_reg(7, 32'h00000001);
        chk_reg(8, 32'hFFFFFFFA);
        chk_reg(2, 32'h00000002);
        chk_reg(1, 32'h00000000);
        chk_reg(3, 32'hFFFFFFFF);
        chk_writes(0);
        t_end(0);

        // ---------------- and ----------------
        t_begin("instr_and");
        p(rv_addi(1, 0, 12'h555));              // 00  addi x1, x0, 0x555
        p(rv_addi(2, 0, 12'h0F0));              // 04  addi x2, x0, 0x0F0
        p(rv_addi(3, 0, -1));                   // 08  addi x3, x0, -1
        p(rv_addi(4, 0, -1366));                // 0C  addi x4, x0, -1366   (0xFFFFFAAA)
        p(rv_and(5, 1, 2));                     // 10  and  x5, x1, x2
        p(rv_and(6, 1, 3));                     // 14  and  x6, x1, x3
        p(rv_and(7, 3, 4));                     // 18  and  x7, x3, x4
        p(rv_and(3, 3, 0));                     // 1C  and  x3, x3, x0
        p(rv_and(1, 1, 4));                     // 20  and  x1, x1, x4
        run(9);
        chk_pc(32'h024);
        chk_reg(5, 32'h00000050);
        chk_reg(6, 32'h00000555);
        chk_reg(7, 32'hFFFFFAAA);
        chk_reg(3, 32'h00000000);
        chk_reg(1, 32'h00000000);
        chk_reg(2, 32'h000000F0);
        chk_reg(4, 32'hFFFFFAAA);
        chk_writes(0);
        t_end(0);

        // ---------------- or ----------------
        t_begin("instr_or");
        p(rv_addi(1, 0, 12'h555));              // 00  addi x1, x0, 0x555
        p(rv_addi(2, 0, 12'h0F0));              // 04  addi x2, x0, 0x0F0
        p(rv_addi(4, 0, -1366));                // 08  addi x4, x0, -1366   (0xFFFFFAAA)
        p(rv_or(5, 1, 2));                      // 0C  or   x5, x1, x2
        p(rv_or(6, 1, 4));                      // 10  or   x6, x1, x4
        p(rv_or(7, 1, 0));                      // 14  or   x7, x1, x0
        p(rv_or(8, 2, 2));                      // 18  or   x8, x2, x2
        p(rv_or(9, 2, 4));                      // 1C  or   x9, x2, x4
        p(rv_or(0, 1, 2));                      // 20  or   x0, x1, x2
        run(9);
        chk_pc(32'h024);
        chk_reg(5, 32'h000005F5);
        chk_reg(6, 32'hFFFFFFFF);
        chk_reg(7, 32'h00000555);
        chk_reg(8, 32'h000000F0);
        chk_reg(9, 32'hFFFFFAFA);
        chk_reg(0, 32'h00000000);
        chk_reg(1, 32'h00000555);
        chk_writes(0);
        t_end(0);

        // ---------------- slt ----------------
        t_begin("instr_slt");
        p(rv_addi(1, 0, 5));                    // 00  addi x1, x0, 5
        p(rv_addi(2, 0, 7));                    // 04  addi x2, x0, 7
        p(rv_addi(3, 0, -1));                   // 08  addi x3, x0, -1
        p(rv_addi(4, 0, -2048));                // 0C  addi x4, x0, -2048
        p(rv_slt(5, 1, 2));                     // 10  slt  x5, x1, x2      5 < 7
        p(rv_slt(6, 3, 1));                     // 14  slt  x6, x3, x1      -1 < 5
        p(rv_slt(7, 4, 3));                     // 18  slt  x7, x4, x3      -2048 < -1
        p(rv_slt(8, 3, 0));                     // 1C  slt  x8, x3, x0      -1 < 0
        p(rv_slt(9, 1, 1));                     // 20  slt  x9, x1, x1      5 < 5 不成立
        p(rv_slt(10, 0, 3));                    // 24  slt  x10, x0, x3     0 < -1 不成立
        p(rv_slt(4, 1, 4));                     // 28  slt  x4, x1, x4      5 < -2048 不成立
        p(rv_slt(2, 2, 1));                     // 2C  slt  x2, x2, x1      7 < 5 不成立
        run(12);
        chk_pc(32'h030);
        chk_reg(5, 32'h00000001);
        chk_reg(6, 32'h00000001);
        chk_reg(7, 32'h00000001);
        chk_reg(8, 32'h00000001);
        chk_reg(9, 32'h00000000);
        chk_reg(10, 32'h00000000);
        chk_reg(4, 32'h00000000);
        chk_reg(2, 32'h00000000);
        chk_reg(1, 32'h00000005);
        chk_reg(3, 32'hFFFFFFFF);
        chk_writes(0);
        t_end(0);

        // ---------------- lw ----------------
        t_begin("instr_lw");
        dset(32'h000, 32'hCAFEF00D);
        dset(32'h040, 32'h12345678);
        dset(32'h044, 32'hDEADBEEF);
        dset(32'h3FC, 32'h0BADC0DE);
        p(rv_lw(1, 12'h040, 0));                // 00  lw   x1, 0x40(x0)
        p(rv_addi(2, 0, 12'h048));              // 04  addi x2, x0, 0x48
        p(rv_lw(3, -4, 2));                     // 08  lw   x3, -4(x2)      地址 0x044
        p(rv_lw(4, 0, 0));                      // 0C  lw   x4, 0(x0)
        p(rv_lw(5, 12'h3FC, 0));                // 10  lw   x5, 0x3FC(x0)
        p(rv_addi(6, 0, -4));                   // 14  addi x6, x0, -4
        p(rv_lw(7, 12'h044, 6));                // 18  lw   x7, 0x44(x6)    地址 0x040
        p(rv_lw(0, 12'h040, 0));                // 1C  lw   x0, 0x40(x0)
        run(8);
        chk_pc(32'h020);
        chk_reg(1, 32'h12345678);
        chk_reg(3, 32'hDEADBEEF);
        chk_reg(4, 32'hCAFEF00D);
        chk_reg(5, 32'h0BADC0DE);
        chk_reg(7, 32'h12345678);
        chk_reg(0, 32'h00000000);
        chk_reg(2, 32'h00000048);
        chk_reg(6, 32'hFFFFFFFC);
        chk_mem(32'h040, 32'h12345678);         // lw 不改写存储器
        chk_mem(32'h044, 32'hDEADBEEF);
        chk_writes(0);
        t_end(0);

        // ---------------- sw ----------------
        t_begin("instr_sw");
        dset(32'h3FC, 32'hFFFFFFFF);
        p(rv_addi(1, 0, 12'h123));              // 00  addi x1, x0, 0x123
        p(rv_sw(1, 12'h010, 0));                // 04  sw   x1, 0x10(x0)
        p(rv_addi(2, 0, 12'h020));              // 08  addi x2, x0, 0x20
        p(rv_addi(3, 0, -1));                   // 0C  addi x3, x0, -1
        p(rv_sw(3, 4, 2));                      // 10  sw   x3, 4(x2)       地址 0x024
        p(rv_sw(1, -8, 2));                     // 14  sw   x1, -8(x2)      地址 0x018
        p(rv_sw(0, 12'h3FC, 0));                // 18  sw   x0, 0x3FC(x0)
        p(rv_sw(2, 12'h07C, 2));                // 1C  sw   x2, 0x7C(x2)    地址 0x09C
        run(8);
        chk_pc(32'h020);
        chk_mem(32'h010, 32'h00000123);
        chk_mem(32'h024, 32'hFFFFFFFF);
        chk_mem(32'h018, 32'h00000123);
        chk_mem(32'h3FC, 32'h00000000);
        chk_mem(32'h09C, 32'h00000020);
        chk_mem(32'h014, 32'h00000000);         // 相邻的字不受影响
        chk_mem(32'h01C, 32'h00000000);
        chk_mem(32'h020, 32'h00000000);
        chk_mem(32'h028, 32'h00000000);
        chk_writes(5);
        chk_reg(1, 32'h00000123);
        chk_reg(2, 32'h00000020);
        chk_reg(3, 32'hFFFFFFFF);
        chk_reg(4, 32'h00000000);               // sw 不写寄存器（这几个编号来自 instr[11:7]）
        chk_reg(16, 32'h00000000);
        chk_reg(24, 32'h00000000);
        chk_reg(28, 32'h00000000);
        t_end(0);

        // ---------------- beq ----------------
        t_begin("instr_beq");
        p(rv_addi(1, 0, 5));                    // 00  addi x1, x0, 5
        p(rv_addi(2, 0, 5));                    // 04  addi x2, x0, 5
        p(rv_beq(1, 2, 32'h010 - 32'h008));     // 08  beq  x1, x2, 0x10    成立
        p(rv_addi(16, 0, 1));                   // 0C  addi x16, x0, 1      被跳过
        p(rv_addi(3, 0, 6));                    // 10  addi x3, x0, 6
        p(rv_beq(1, 3, 32'h01C - 32'h014));     // 14  beq  x1, x3, 0x1C    不成立
        p(rv_addi(17, 0, 1));                   // 18  addi x17, x0, 1
        p(rv_beq(0, 0, 32'h028 - 32'h01C));     // 1C  beq  x0, x0, 0x28    成立
        p(rv_addi(18, 0, 1));                   // 20  addi x18, x0, 1
        p(rv_beq(1, 2, 32'h030 - 32'h024));     // 24  beq  x1, x2, 0x30    成立
        p(rv_beq(2, 1, 32'h020 - 32'h028));     // 28  beq  x2, x1, 0x20    成立，向后跳
        p(rv_addi(19, 0, 1));                   // 2C  addi x19, x0, 1      执行不到
        p(rv_addi(20, 0, 1));                   // 30  addi x20, x0, 1
        p(rv_beq(0, 0, 32'h900 - 32'h034));     // 34  beq  x0, x0, 0x900   成立，远距离
        p(rv_addi(21, 0, 1));                   // 38  addi x21, x0, 1
        org(32'h900);
        p(rv_beq(1, 2, 32'h038 - 32'h900));     // 900 beq  x1, x2, 0x38    成立，远距离向后
        p(rv_addi(22, 0, 1));                   // 904 addi x22, x0, 1      执行不到
        // 执行顺序：00 04 08 10 14 18 1C 28 20 24 30 34 900 38
        run(14);
        chk_pc(32'h03C);
        chk_reg(16, 32'h00000000);
        chk_reg(17, 32'h00000001);
        chk_reg(18, 32'h00000001);
        chk_reg(19, 32'h00000000);
        chk_reg(20, 32'h00000001);
        chk_reg(21, 32'h00000001);
        chk_reg(22, 32'h00000000);
        chk_reg(1, 32'h00000005);
        chk_reg(2, 32'h00000005);
        chk_reg(3, 32'h00000006);
        chk_reg(8, 32'h00000000);               // beq 不写寄存器（这几个编号来自 instr[11:7]）
        chk_reg(12, 32'h00000000);
        chk_reg(13, 32'h00000000);
        chk_reg(24, 32'h00000000);
        chk_reg(25, 32'h00000000);
        chk_writes(0);
        t_end(0);

        // ---------------- bne ----------------
        t_begin("instr_bne");
        p(rv_addi(1, 0, 5));                    // 00  addi x1, x0, 5
        p(rv_addi(2, 0, 6));                    // 04  addi x2, x0, 6
        p(rv_bne(1, 2, 32'h010 - 32'h008));     // 08  bne  x1, x2, 0x10    成立
        p(rv_addi(16, 0, 1));                   // 0C  addi x16, x0, 1      被跳过
        p(rv_addi(3, 0, 5));                    // 10  addi x3, x0, 5
        p(rv_bne(1, 3, 32'h01C - 32'h014));     // 14  bne  x1, x3, 0x1C    不成立
        p(rv_addi(17, 0, 1));                   // 18  addi x17, x0, 1
        p(rv_bne(1, 2, 32'h028 - 32'h01C));     // 1C  bne  x1, x2, 0x28    成立
        p(rv_addi(18, 0, 1));                   // 20  addi x18, x0, 1
        p(rv_bne(2, 1, 32'h030 - 32'h024));     // 24  bne  x2, x1, 0x30    成立
        p(rv_bne(1, 0, 32'h020 - 32'h028));     // 28  bne  x1, x0, 0x20    成立，向后跳
        p(rv_addi(19, 0, 1));                   // 2C  addi x19, x0, 1      执行不到
        p(rv_addi(4, 0, 3));                    // 30  addi x4, x0, 3       循环 3 次
        p(rv_addi(20, 20, 2));                  // 34  addi x20, x20, 2
        p(rv_addi(4, 4, -1));                   // 38  addi x4, x4, -1
        p(rv_bne(4, 0, 32'h034 - 32'h03C));     // 3C  bne  x4, x0, 0x34
        p(rv_bne(1, 2, 32'h900 - 32'h040));     // 40  bne  x1, x2, 0x900   成立，远距离
        p(rv_addi(21, 0, 1));                   // 44  addi x21, x0, 1
        org(32'h900);
        p(rv_bne(2, 1, 32'h044 - 32'h900));     // 900 bne  x2, x1, 0x44    成立，远距离向后
        p(rv_addi(22, 0, 1));                   // 904 addi x22, x0, 1      执行不到
        // 执行顺序：00 04 08 10 14 18 1C 28 20 24 30 (34 38 3C)x3 40 900 44
        run(23);
        chk_pc(32'h048);
        chk_reg(16, 32'h00000000);
        chk_reg(17, 32'h00000001);
        chk_reg(18, 32'h00000001);
        chk_reg(19, 32'h00000000);
        chk_reg(20, 32'h00000006);
        chk_reg(4, 32'h00000000);
        chk_reg(21, 32'h00000001);
        chk_reg(22, 32'h00000000);
        chk_reg(1, 32'h00000005);
        chk_reg(2, 32'h00000006);
        chk_reg(8, 32'h00000000);               // bne 不写寄存器（这几个编号来自 instr[11:7]）
        chk_reg(12, 32'h00000000);
        chk_reg(25, 32'h00000000);
        chk_writes(0);
        t_end(0);

        // ---------------- jal ----------------
        t_begin("instr_jal");
        p(rv_jal(1, 32'h00C - 32'h000));        // 00  jal  x1, 0x0C        x1 = 0x04
        p(rv_addi(16, 0, 1));                   // 04  addi x16, x0, 1
        p(rv_jal(0, 32'h018 - 32'h008));        // 08  jal  x0, 0x18
        p(rv_addi(17, 0, 1));                   // 0C  addi x17, x0, 1
        p(rv_jal(2, 32'h004 - 32'h010));        // 10  jal  x2, 0x04        向后跳，x2 = 0x14
        p(rv_addi(18, 0, 1));                   // 14  addi x18, x0, 1      执行不到
        p(rv_jal(3, 32'h020 - 32'h018));        // 18  jal  x3, 0x20        x3 = 0x1C
        p(rv_addi(19, 0, 1));                   // 1C  addi x19, x0, 1      执行不到
        p(rv_addi(20, 0, 1));                   // 20  addi x20, x0, 1
        p(rv_jal(4, 32'h900 - 32'h024));        // 24  jal  x4, 0x900       远距离，x4 = 0x28
        p(rv_addi(21, 0, 1));                   // 28  addi x21, x0, 1
        org(32'h900);
        p(rv_jal(5, 32'h028 - 32'h900));        // 900 jal  x5, 0x28        远距离向后，x5 = 0x904
        p(rv_addi(22, 0, 1));                   // 904 addi x22, x0, 1      执行不到
        // 执行顺序：00 0C 10 04 08 18 20 24 900 28
        run(10);
        chk_pc(32'h02C);
        chk_reg(1, 32'h00000004);
        chk_reg(2, 32'h00000014);
        chk_reg(3, 32'h0000001C);
        chk_reg(4, 32'h00000028);
        chk_reg(5, 32'h00000904);
        chk_reg(0, 32'h00000000);
        chk_reg(16, 32'h00000001);
        chk_reg(17, 32'h00000001);
        chk_reg(18, 32'h00000000);
        chk_reg(19, 32'h00000000);
        chk_reg(20, 32'h00000001);
        chk_reg(21, 32'h00000001);
        chk_reg(22, 32'h00000000);
        chk_writes(0);
        t_end(0);

        // ---------------- lui ----------------
        t_begin("instr_lui");
        p(rv_lui(1, 20'h12345));                // 00  lui  x1, 0x12345
        p(rv_lui(2, 20'hFFFFF));                // 04  lui  x2, 0xFFFFF
        p(rv_lui(3, 20'h80000));                // 08  lui  x3, 0x80000
        p(rv_lui(4, 20'h00001));                // 0C  lui  x4, 0x00001
        p(rv_addi(4, 4, -1));                   // 10  addi x4, x4, -1
        p(rv_lui(5, 20'hABCDE));                // 14  lui  x5, 0xABCDE
        p(rv_addi(5, 5, 12'h789));              // 18  addi x5, x5, 0x789
        p(rv_lui(0, 20'h12345));                // 1C  lui  x0, 0x12345
        p(rv_addi(6, 0, -1));                   // 20  addi x6, x0, -1
        p(rv_lui(6, 20'h00000));                // 24  lui  x6, 0x00000     整个寄存器被改写
        run(10);
        chk_pc(32'h028);
        chk_reg(1, 32'h12345000);
        chk_reg(2, 32'hFFFFF000);
        chk_reg(3, 32'h80000000);
        chk_reg(4, 32'h00000FFF);
        chk_reg(5, 32'hABCDE789);
        chk_reg(0, 32'h00000000);
        chk_reg(6, 32'h00000000);
        chk_writes(0);
        t_end(0);

        // ============================================================
        // 第二部分：复位与暂停
        // ============================================================

        // ---------------- 复位把 PC 和 32 个寄存器清零 ----------------
        t_begin("ctrl_reset");
        p(rv_addi(1, 0, 11));                   // 00  addi x1, x0, 11
        p(rv_addi(2, 0, 22));                   // 04  addi x2, x0, 22
        p(rv_addi(31, 0, -1));                  // 08  addi x31, x0, -1
        p(rv_jal(5, 32'h014 - 32'h00C));        // 0C  jal  x5, 0x14
        p(rv_addi(6, 0, 1));                    // 10  addi x6, x0, 1       被跳过
        p(rv_addi(7, 0, 77));                   // 14  addi x7, x0, 77
        run(5);
        chk_pc(32'h018);                        // 先确认状态已经不是复位值
        chk_reg(1, 32'h0000000B);
        chk_reg(31, 32'hFFFFFFFF);
        chk_reg(5, 32'h00000010);
        rst = 1'b1;
        tick;
        rst = 1'b0;
        chk_pc(32'h000);
        for (i = 0; i < 32; i = i + 1)
            chk_reg(i, 32'h00000000);
        run(3);                                 // 复位后从地址 0 重新执行
        chk_pc(32'h00C);
        chk_reg(1, 32'h0000000B);
        chk_reg(2, 32'h00000016);
        chk_reg(31, 32'hFFFFFFFF);
        chk_reg(5, 32'h00000000);
        t_end(1);

        // ---------------- 复位期间不写存储器，复位优先于暂停 ----------------
        t_begin("ctrl_reset_we");
        p(rv_addi(1, 0, 12'h055));              // 00  addi x1, x0, 0x55
        p(rv_sw(1, 12'h040, 0));                // 04  sw   x1, 0x40(x0)
        p(rv_addi(2, 0, 1));                    // 08  addi x2, x0, 1
        run(1);                                 // PC 停在 sw 上
        chk_pc(32'h004);
        rst = 1'b1;
        chk_we(1'b0);                           // rst = 1 时 dmem_we 必须为 0
        tick;
        rst = 1'b0;
        chk_pc(32'h000);
        chk_reg(1, 32'h00000000);
        chk_mem(32'h040, 32'h00000000);
        chk_writes(0);
        run(1);                                 // 再次走到 sw
        chk_pc(32'h004);
        en  = 1'b0;                             // rst 和 en = 0 同时出现，仍然要复位
        rst = 1'b1;
        chk_we(1'b0);
        tick;
        rst = 1'b0;
        chk_pc(32'h000);
        chk_reg(1, 32'h00000000);
        chk_mem(32'h040, 32'h00000000);
        chk_writes(0);
        en  = 1'b1;
        run(2);                                 // 恢复后 sw 正常执行一次
        chk_pc(32'h008);
        chk_mem(32'h040, 32'h00000055);
        chk_writes(1);
        t_end(1);

        // ---------------- 暂停时 PC 和寄存器保持 ----------------
        t_begin("ctrl_pause_hold");
        p(rv_addi(1, 0, 1));                    // 00  addi x1, x0, 1
        p(rv_addi(1, 1, 1));                    // 04  addi x1, x1, 1
        p(rv_jal(2, 32'h010 - 32'h008));        // 08  jal  x2, 0x10
        p(rv_addi(3, 0, 1));                    // 0C  addi x3, x0, 1       被跳过
        p(rv_beq(0, 0, 32'h018 - 32'h010));     // 10  beq  x0, x0, 0x18
        p(rv_addi(4, 0, 1));                    // 14  addi x4, x0, 1       被跳过
        p(rv_addi(1, 1, 1));                    // 18  addi x1, x1, 1
        run(1);
        en = 1'b0;                              // 停在 addi x1, x1, 1：不能重复累加
        run(3);
        chk_pc(32'h004);
        chk_reg(1, 32'h00000001);
        en = 1'b1;
        run(1);
        chk_pc(32'h008);
        chk_reg(1, 32'h00000002);
        en = 1'b0;                              // 停在 jal：不跳转，也不写返回地址
        run(3);
        chk_pc(32'h008);
        chk_reg(2, 32'h00000000);
        en = 1'b1;
        run(1);
        chk_pc(32'h010);
        chk_reg(2, 32'h0000000C);
        en = 1'b0;                              // 停在成立的 beq：不跳转
        run(3);
        chk_pc(32'h010);
        en = 1'b1;
        run(2);
        chk_pc(32'h01C);
        chk_reg(1, 32'h00000003);
        chk_reg(3, 32'h00000000);
        chk_reg(4, 32'h00000000);
        chk_writes(0);
        t_end(1);

        // ---------------- 暂停时不写存储器 ----------------
        t_begin("ctrl_pause_we");
        p(rv_addi(1, 0, 12'h055));              // 00  addi x1, x0, 0x55
        p(rv_sw(1, 12'h040, 0));                // 04  sw   x1, 0x40(x0)
        p(rv_addi(2, 0, 1));                    // 08  addi x2, x0, 1
        run(1);                                 // PC 停在 sw 上
        en = 1'b0;
        chk_we(1'b0);                           // en = 0 时 dmem_we 必须为 0
        run(3);
        chk_we(1'b0);
        chk_pc(32'h004);
        chk_mem(32'h040, 32'h00000000);
        chk_writes(0);
        en = 1'b1;
        run(1);                                 // 恢复后只写一次
        chk_pc(32'h008);
        chk_mem(32'h040, 32'h00000055);
        chk_writes(1);
        en = 1'b0;
        run(2);
        chk_reg(2, 32'h00000000);
        chk_writes(1);
        en = 1'b1;
        run(1);
        chk_reg(2, 32'h00000001);
        chk_pc(32'h00C);
        t_end(1);

        // ---------------- 反复暂停后结果与连续执行相同 ----------------
        t_begin("ctrl_resume");
        p(rv_addi(1, 0, 4));                    // 00  addi x1, x0, 4
        p(rv_addi(2, 0, 0));                    // 04  addi x2, x0, 0
        p(rv_add(2, 2, 1));                     // 08  add  x2, x2, x1      求 4+3+2+1
        p(rv_addi(1, 1, -1));                   // 0C  addi x1, x1, -1
        p(rv_bne(1, 0, 32'h008 - 32'h010));     // 10  bne  x1, x0, 0x08
        p(rv_sw(2, 12'h080, 0));                // 14  sw   x2, 0x80(x0)
        p(rv_lw(3, 12'h080, 0));                // 18  lw   x3, 0x80(x0)
        p(rv_jal(4, 32'h024 - 32'h01C));        // 1C  jal  x4, 0x24
        p(rv_addi(5, 0, 1));                    // 20  addi x5, x0, 1       被跳过
        p(rv_addi(6, 0, 1));                    // 24  addi x6, x0, 1
        // 共执行 18 条指令，每条之前分别暂停 0、1、2 个周期
        for (i = 0; i < 18; i = i + 1) begin
            en = 1'b0;
            run(i % 3);
            en = 1'b1;
            run(1);
        end
        chk_pc(32'h028);
        chk_reg(1, 32'h00000000);
        chk_reg(2, 32'h0000000A);
        chk_reg(3, 32'h0000000A);
        chk_reg(4, 32'h00000020);
        chk_reg(5, 32'h00000000);
        chk_reg(6, 32'h00000001);
        chk_mem(32'h080, 32'h0000000A);
        chk_writes(1);
        t_end(1);

        $display("SUMMARY ta_tb_cpu instr_passed=%0d instr_total=%0d ctrl_passed=%0d ctrl_total=%0d",
                 n_pass_instr, n_total_instr, n_pass_ctrl, n_total_ctrl);
        $finish;
    end

endmodule
