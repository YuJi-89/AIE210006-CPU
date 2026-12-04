// T1 公开测试：立即数生成器
//
// 在提交包根目录运行（ta/ 与 rtl.f 同级）：
//   iverilog -g2001 -s ta_tb_imm_gen -o ta_tb_imm_gen.vvp -f rtl.f ta/tb/ta_tb_imm_gen.v
//   vvp ta_tb_imm_gen.vvp
//
// imm_gen 只看 instr[6:0]。测试会在其余字段填入任意值，
// 包括不属于 12 条指令的 funct3，立即数仍应按操作码对应的格式给出。
`timescale 1ns/1ps

module ta_tb_imm_gen;

    reg  [31:0] instr;
    wire [31:0] imm;

    imm_gen dut (
        .instr (instr),
        .imm   (imm)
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

    task check;
        input [31:0] word;
        input [31:0] want;
        begin
            instr = word;
            #1;
            if (imm !== want) begin
                t_err = t_err + 1;
                if (t_err <= 5)
                    $display("    instr=%h: imm=%h, expected %h", word, imm, want);
            end
        end
    endtask

    // ---------------- 按格式拼出指令字 ----------------
    // fill 提供 rd、rs1、rs2、funct3 等无关字段的内容
    function [31:0] enc_i;
        input [6:0]  opcode;
        input [11:0] v;
        input [31:0] fill;
        begin
            enc_i = {v, fill[19:7], opcode};
        end
    endfunction

    function [31:0] enc_s;
        input [11:0] v;
        input [31:0] fill;
        begin
            enc_s = {v[11:5], fill[24:12], v[4:0], 7'h23};
        end
    endfunction

    function [31:0] enc_b;
        input [12:0] v;
        input [31:0] fill;
        begin
            enc_b = {v[12], v[10:5], fill[24:12], v[4:1], v[11], 7'h63};
        end
    endfunction

    function [31:0] enc_u;
        input [19:0] v;
        input [31:0] fill;
        begin
            enc_u = {v, fill[11:7], 7'h37};
        end
    endfunction

    function [31:0] enc_j;
        input [20:0] v;
        input [31:0] fill;
        begin
            enc_j = {v[20], v[10:1], v[11], v[19:12], fill[11:7], 7'h6F};
        end
    endfunction

    integer     i;
    integer     seed;
    reg [31:0]  r;
    reg [31:0]  fill;
    reg [11:0]  v12;
    reg [12:0]  v13;
    reg [19:0]  v20;
    reg [20:0]  v21;

    initial begin
        n_pass  = 0;
        n_total = 0;
        seed    = 210006;

        // ---------------- I 型：addi、lw ----------------
        t_begin("imm_i");
        check(32'hFFF00093, 32'hFFFFFFFF);      // addi x1, x0, -1
        check(32'h00500113, 32'h00000005);      // addi x2, x0, 5
        check(32'h00812283, 32'h00000008);      // lw   x5, 8(x2)
        check(32'h7FF00093, 32'h000007FF);      // addi x1, x0, 2047
        check(32'h80000093, 32'hFFFFF800);      // addi x1, x0, -2048
        for (i = 0; i < 12; i = i + 1) begin    // 每次只有一位为 1
            v12 = 12'd1 << i;
            check(enc_i(7'h13, v12, 32'd0),        {{20{v12[11]}}, v12});
            check(enc_i(7'h03, v12, 32'hFFFFFFFF), {{20{v12[11]}}, v12});
        end
        for (i = 0; i < 100; i = i + 1) begin
            r    = $random(seed);
            fill = $random(seed);
            v12  = r[11:0];
            check(enc_i((i % 2) ? 7'h13 : 7'h03, v12, fill), {{20{v12[11]}}, v12});
        end
        t_end;

        // ---------------- S 型：sw ----------------
        t_begin("imm_s");
        check(32'h00512623, 32'h0000000C);      // sw x5, 12(x2)
        check(32'hFE512E23, 32'hFFFFFFFC);      // sw x5, -4(x2)
        for (i = 0; i < 12; i = i + 1) begin
            v12 = 12'd1 << i;
            check(enc_s(v12, 32'd0),        {{20{v12[11]}}, v12});
            check(enc_s(v12, 32'hFFFFFFFF), {{20{v12[11]}}, v12});
        end
        for (i = 0; i < 100; i = i + 1) begin
            r    = $random(seed);
            fill = $random(seed);
            v12  = r[11:0];
            check(enc_s(v12, fill), {{20{v12[11]}}, v12});
        end
        t_end;

        // ---------------- B 型：beq、bne ----------------
        t_begin("imm_b");
        check(32'h00208463, 32'h00000008);      // beq x1, x2, +8
        check(32'h00209463, 32'h00000008);      // bne x1, x2, +8
        check(32'hFE000EE3, 32'hFFFFFFFC);      // beq x0, x0, -4
        for (i = 1; i < 13; i = i + 1) begin
            v13 = 13'd1 << i;
            check(enc_b(v13, 32'd0),        {{19{v13[12]}}, v13});
            check(enc_b(v13, 32'hFFFFFFFF), {{19{v13[12]}}, v13});
        end
        for (i = 0; i < 100; i = i + 1) begin
            r    = $random(seed);
            fill = $random(seed);
            v13  = {r[12:1], 1'b0};
            check(enc_b(v13, fill), {{19{v13[12]}}, v13});
        end
        t_end;

        // ---------------- U 型：lui ----------------
        t_begin("imm_u");
        check(32'h123452B7, 32'h12345000);      // lui x5, 0x12345
        check(32'hFFFFF0B7, 32'hFFFFF000);      // lui x1, 0xFFFFF
        check(32'h000010B7, 32'h00001000);      // lui x1, 0x00001
        check(32'h80000FB7, 32'h80000000);      // lui x31, 0x80000
        for (i = 0; i < 100; i = i + 1) begin
            r    = $random(seed);
            fill = $random(seed);
            v20  = r[19:0];
            check(enc_u(v20, fill), {v20, 12'b0});
        end
        t_end;

        // ---------------- J 型：jal ----------------
        t_begin("imm_j");
        check(32'h0000006F, 32'h00000000);      // jal x0, 0
        check(32'h008000EF, 32'h00000008);      // jal x1, +8
        check(32'hFF9FF06F, 32'hFFFFFFF8);      // jal x0, -8
        for (i = 1; i < 21; i = i + 1) begin
            v21 = 21'd1 << i;
            check(enc_j(v21, 32'd0),        {{11{v21[20]}}, v21});
            check(enc_j(v21, 32'hFFFFFFFF), {{11{v21[20]}}, v21});
        end
        for (i = 0; i < 100; i = i + 1) begin
            r    = $random(seed);
            fill = $random(seed);
            v21  = {r[20:1], 1'b0};
            check(enc_j(v21, fill), {{11{v21[20]}}, v21});
        end
        t_end;

        // ---------------- 表外操作码输出 0 ----------------
        t_begin("imm_other_opcode");
        check(32'h002081B3, 32'd0);             // add x3, x1, x2（R 型）
        check(32'h402081B3, 32'd0);             // sub x3, x1, x2
        check(32'hFFFFFFB3, 32'd0);             // 0x33，其余位全 1
        check(32'h00008067, 32'd0);             // jalr x0, 0(x1)
        check(32'hFFFFFFE7, 32'd0);             // 0x67，其余位全 1
        check(32'h12345297, 32'd0);             // auipc x5, 0x12345
        check(32'hFFFFFF97, 32'd0);             // 0x17，其余位全 1
        check(32'h00000000, 32'd0);
        check(32'hFFFFFFFF, 32'd0);             // 0x7F
        for (i = 0; i < 128; i = i + 1) begin   // 所有不在表内的 7 位操作码
            if (i != 7'h13 && i != 7'h03 && i != 7'h23 &&
                i != 7'h63 && i != 7'h37 && i != 7'h6F) begin
                r = $random(seed);
                check({r[31:7], i[6:0]}, 32'd0);
                check({25'h1FFFFFF, i[6:0]}, 32'd0);
            end
        end
        t_end;

        $display("SUMMARY ta_tb_imm_gen passed=%0d total=%0d", n_pass, n_total);
        $finish;
    end

endmodule
