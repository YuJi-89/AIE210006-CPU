// T1 公开测试：ALU
//
// 在提交包根目录运行（ta/ 与 rtl.f 同级）：
//   iverilog -g2001 -s ta_tb_alu -o ta_tb_alu.vvp -f rtl.f ta/tb/ta_tb_alu.v
//   vvp ta_tb_alu.vvp
//
// 每个测试项输出一行 [PASS] 或 [FAIL]，最后一行是 SUMMARY。
`timescale 1ns/1ps

module ta_tb_alu;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [2:0]  alu_op;
    wire [31:0] result;
    wire        zero;

    alu dut (
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .result (result),
        .zero   (zero)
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

    // 给出输入，1 ns 后核对 result 和 zero
    task check;
        input [31:0] ta;
        input [31:0] tb;
        input [2:0]  top;
        input [31:0] want;
        reg          want_zero;
        begin
            a = ta;
            b = tb;
            alu_op = top;
            #1;
            want_zero = (want == 32'd0);
            if (result !== want || zero !== want_zero) begin
                t_err = t_err + 1;
                if (t_err <= 5)
                    $display("    alu_op=%b a=%h b=%h: result=%h zero=%b, expected result=%h zero=%b",
                             top, ta, tb, result, zero, want, want_zero);
            end
        end
    endtask

    // 期望值模型，只用于随机测试
    function [31:0] model;
        input [31:0] fa;
        input [31:0] fb;
        input [2:0]  fop;
        begin
            case (fop)
                3'b000:  model = fa + fb;
                3'b001:  model = fa - fb;
                3'b010:  model = fa & fb;
                3'b011:  model = fa | fb;
                3'b100:  model = ($signed(fa) < $signed(fb)) ? 32'd1 : 32'd0;
                default: model = 32'd0;
            endcase
        end
    endfunction

    integer    i;
    integer    seed;
    reg [31:0] ra;
    reg [31:0] rb;

    initial begin
        n_pass  = 0;
        n_total = 0;
        seed    = 210006;

        // ---------------- 加 ----------------
        t_begin("alu_add");
        check(32'd5,        32'd7,        3'b000, 32'd12);
        check(32'd0,        32'd0,        3'b000, 32'd0);
        check(32'hFFFFFFFF, 32'd1,        3'b000, 32'd0);          // 只保留低 32 位
        check(32'h7FFFFFFF, 32'd1,        3'b000, 32'h80000000);
        check(32'h80000000, 32'h80000000, 3'b000, 32'd0);
        check(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b000, 32'hFFFFFFFE);
        check(32'h12345678, 32'h11111111, 3'b000, 32'h23456789);
        t_end;

        // ---------------- 减 ----------------
        t_begin("alu_sub");
        check(32'd7,        32'd5,        3'b001, 32'd2);
        check(32'd5,        32'd7,        3'b001, 32'hFFFFFFFE);
        check(32'd5,        32'd5,        3'b001, 32'd0);
        check(32'd0,        32'd1,        3'b001, 32'hFFFFFFFF);
        check(32'h80000000, 32'd1,        3'b001, 32'h7FFFFFFF);
        check(32'd0,        32'hFFFFFFFF, 3'b001, 32'd1);
        check(32'h23456789, 32'h11111111, 3'b001, 32'h12345678);
        t_end;

        // ---------------- 按位与 ----------------
        t_begin("alu_and");
        check(32'hF0F0F0F0, 32'h0FF00FF0, 3'b010, 32'h00F000F0);
        check(32'hFFFFFFFF, 32'h12345678, 3'b010, 32'h12345678);
        check(32'hAAAAAAAA, 32'h55555555, 3'b010, 32'd0);
        check(32'd0,        32'hFFFFFFFF, 3'b010, 32'd0);
        check(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b010, 32'hFFFFFFFF);
        t_end;

        // ---------------- 按位或 ----------------
        t_begin("alu_or");
        check(32'hF0F0F0F0, 32'h0FF00FF0, 3'b011, 32'hFFF0FFF0);
        check(32'hAAAAAAAA, 32'h55555555, 3'b011, 32'hFFFFFFFF);
        check(32'd0,        32'h12345678, 3'b011, 32'h12345678);
        check(32'd0,        32'd0,        3'b011, 32'd0);
        check(32'h80000000, 32'h00000001, 3'b011, 32'h80000001);
        t_end;

        // ---------------- 有符号小于 ----------------
        t_begin("alu_slt");
        check(32'd5,        32'd7,        3'b100, 32'd1);
        check(32'd7,        32'd5,        3'b100, 32'd0);
        check(32'd5,        32'd5,        3'b100, 32'd0);
        check(32'hFFFFFFFF, 32'd1,        3'b100, 32'd1);          // -1 < 1
        check(32'd1,        32'hFFFFFFFF, 3'b100, 32'd0);          // 1 < -1 不成立
        check(32'hFFFFFFFE, 32'hFFFFFFFF, 3'b100, 32'd1);          // -2 < -1
        check(32'hFFFFFFFF, 32'hFFFFFFFE, 3'b100, 32'd0);
        check(32'h80000000, 32'h7FFFFFFF, 3'b100, 32'd1);          // 最小负数 < 最大正数
        check(32'h7FFFFFFF, 32'h80000000, 3'b100, 32'd0);          // 相减会溢出的情况
        check(32'h80000000, 32'd0,        3'b100, 32'd1);
        check(32'd0,        32'h80000000, 3'b100, 32'd0);
        t_end;

        // ---------------- 未定义的 alu_op 输出 0 ----------------
        t_begin("alu_undefined_op");
        check(32'h12345678, 32'h9ABCDEF0, 3'b101, 32'd0);
        check(32'h12345678, 32'h9ABCDEF0, 3'b110, 32'd0);
        check(32'h12345678, 32'h9ABCDEF0, 3'b111, 32'd0);
        check(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b101, 32'd0);
        check(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b110, 32'd0);
        check(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b111, 32'd0);
        t_end;

        // ---------------- 随机输入，8 种 alu_op 轮流 ----------------
        t_begin("alu_random");
        for (i = 0; i < 400; i = i + 1) begin
            ra = $random(seed);
            rb = $random(seed);
            check(ra, rb, i % 8, model(ra, rb, i % 8));
        end
        t_end;

        $display("SUMMARY ta_tb_alu passed=%0d total=%0d", n_pass, n_total);
        $finish;
    end

endmodule
