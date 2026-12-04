// T1 公开测试：寄存器堆
//
// 在提交包根目录运行（ta/ 与 rtl.f 同级）：
//   iverilog -g2001 -s ta_tb_regfile -o ta_tb_regfile.vvp -f rtl.f ta/tb/ta_tb_regfile.v
//   vvp ta_tb_regfile.vvp
//
// 时钟由测试平台手动翻转：tick 产生一个上升沿，其余时间 clk 保持为 0。
// 读端口在不产生时钟沿的情况下核对，因此要求三个读端口都是组合读。
`timescale 1ns/1ps

module ta_tb_regfile;

    reg         clk;
    reg         rst;
    reg  [4:0]  raddr1;
    reg  [4:0]  raddr2;
    reg         we;
    reg  [4:0]  waddr;
    reg  [31:0] wdata;
    reg  [4:0]  dbg_addr;
    wire [31:0] rdata1;
    wire [31:0] rdata2;
    wire [31:0] dbg_data;

    regfile dut (
        .clk      (clk),
        .rst      (rst),
        .raddr1   (raddr1),
        .raddr2   (raddr2),
        .we       (we),
        .waddr    (waddr),
        .wdata    (wdata),
        .dbg_addr (dbg_addr),
        .rdata1   (rdata1),
        .rdata2   (rdata2),
        .dbg_data (dbg_data)
    );

    // ---------------- 测试记账 ----------------
    reg [8*24-1:0] t_name;
    integer t_err;
    integer n_pass;
    integer n_total;

    task t_begin;
        input [8*24-1:0] name;
        begin
            t_name = name;
            t_err  = 0;
        end
    endtask

    task t_end;
        begin
            n_total = n_total + 1;
            if (t_err == 0) begin
                n_pass = n_pass + 1;
                $display("[PASS] %0s", t_name);
            end else begin
                $display("[FAIL] %0s (%0d mismatches)", t_name, t_err);
            end
        end
    endtask

    // ---------------- 激励 ----------------
    // 一个时钟周期：输入先稳定 5 ns，再给上升沿
    task tick;
        begin
            #5 clk = 1'b1;
            #5 clk = 1'b0;
        end
    endtask

    // 用一个上升沿写入一个寄存器
    task write_reg;
        input [4:0]  addr;
        input [31:0] data;
        begin
            we    = 1'b1;
            waddr = addr;
            wdata = data;
            tick;
            we    = 1'b0;
        end
    endtask

    // 核对三个读端口当前的输出（不改地址、不给时钟）
    task expect_ports;
        input [31:0] want1;
        input [31:0] want2;
        input [31:0] want_dbg;
        begin
            #1;
            if (rdata1 !== want1 || rdata2 !== want2 || dbg_data !== want_dbg) begin
                t_err = t_err + 1;
                if (t_err <= 5)
                    $display("    raddr1=%0d raddr2=%0d dbg_addr=%0d: rdata1=%h rdata2=%h dbg_data=%h, expected %h %h %h",
                             raddr1, raddr2, dbg_addr, rdata1, rdata2, dbg_data, want1, want2, want_dbg);
            end
        end
    endtask

    // 三个读端口都读同一个寄存器
    task expect_reg;
        input [4:0]  addr;
        input [31:0] want;
        begin
            raddr1   = addr;
            raddr2   = addr;
            dbg_addr = addr;
            expect_ports(want, want, want);
        end
    endtask

    // 每个寄存器一个互不相同的测试值
    function [31:0] pattern;
        input [4:0] idx;
        begin
            pattern = ({27'd0, idx} * 32'h01234567) ^ 32'hDEADBEEF;
        end
    endfunction

    integer i;

    initial begin
        n_pass   = 0;
        n_total  = 0;
        clk      = 1'b0;
        rst      = 1'b1;
        we       = 1'b0;
        waddr    = 5'd0;
        wdata    = 32'd0;
        raddr1   = 5'd0;
        raddr2   = 5'd0;
        dbg_addr = 5'd0;
        tick;
        rst = 1'b0;

        // ---------------- 复位后全部为 0 ----------------
        t_begin("rf_after_reset");
        for (i = 0; i < 32; i = i + 1)
            expect_reg(i, 32'd0);
        t_end;

        // ---------------- 写入后读回 ----------------
        t_begin("rf_write_read");
        for (i = 1; i < 32; i = i + 1)
            write_reg(i, pattern(i));
        for (i = 1; i < 32; i = i + 1)          // 全部写完再读，能发现地址串扰
            expect_reg(i, pattern(i));
        write_reg(5'd10, 32'h00000000);         // 覆盖写
        write_reg(5'd21, 32'hFFFFFFFF);
        expect_reg(5'd10, 32'h00000000);
        expect_reg(5'd21, 32'hFFFFFFFF);
        expect_reg(5'd9,  pattern(9));          // 相邻寄存器不受影响
        expect_reg(5'd11, pattern(11));
        expect_reg(5'd20, pattern(20));
        expect_reg(5'd22, pattern(22));
        t_end;

        // ---------------- 三个读端口互相独立 ----------------
        t_begin("rf_three_ports");
        raddr1 = 5'd1;  raddr2 = 5'd2;  dbg_addr = 5'd3;
        expect_ports(pattern(1), pattern(2), pattern(3));
        raddr1 = 5'd31; raddr2 = 5'd0;  dbg_addr = 5'd16;
        expect_ports(pattern(31), 32'd0, pattern(16));
        raddr1 = 5'd0;  raddr2 = 5'd17; dbg_addr = 5'd0;
        expect_ports(32'd0, pattern(17), 32'd0);
        t_end;

        // ---------------- x0 恒为 0 ----------------
        t_begin("rf_x0");
        write_reg(5'd0, 32'hFFFFFFFF);
        expect_reg(5'd0, 32'd0);
        write_reg(5'd0, 32'h12345678);
        expect_reg(5'd0, 32'd0);
        expect_reg(5'd1, pattern(1));           // 写 x0 不影响其他寄存器
        t_end;

        // ---------------- we = 0 时不写 ----------------
        t_begin("rf_we_low");
        we    = 1'b0;
        waddr = 5'd5;
        wdata = 32'hCAFEF00D;
        tick;
        tick;
        expect_reg(5'd5, pattern(5));
        t_end;

        // ---------------- 同址读写：上升沿前读旧值，之后读新值 ----------------
        t_begin("rf_same_addr");
        write_reg(5'd5, 32'd7);
        raddr1   = 5'd5;
        raddr2   = 5'd5;
        dbg_addr = 5'd5;
        we       = 1'b1;
        waddr    = 5'd5;
        wdata    = 32'd9;
        expect_ports(32'd7, 32'd7, 32'd7);      // 还没有上升沿，wdata 不能直通到读口
        tick;
        we       = 1'b0;
        expect_ports(32'd9, 32'd9, 32'd9);
        t_end;

        // ---------------- 同步复位清零，且复位优先于写 ----------------
        t_begin("rf_reset");
        rst   = 1'b1;
        we    = 1'b1;
        waddr = 5'd7;
        wdata = 32'hFFFFFFFF;
        tick;
        rst   = 1'b0;
        we    = 1'b0;
        for (i = 0; i < 32; i = i + 1)
            expect_reg(i, 32'd0);
        write_reg(5'd7, 32'h0000ABCD);          // 复位之后仍可正常写入
        expect_reg(5'd7, 32'h0000ABCD);
        expect_reg(5'd8, 32'd0);
        t_end;

        $display("SUMMARY ta_tb_regfile passed=%0d total=%0d", n_pass, n_total);
        $finish;
    end

endmodule
