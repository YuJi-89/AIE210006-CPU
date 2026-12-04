// T2 公开测试：冒泡排序
//
// 在提交包根目录运行（ta/ 与 rtl.f 同级）：
//   iverilog -g2001 -s ta_tb_bubble -o ta_tb_bubble.vvp -f rtl.f ta/tb/ta_tb_bubble.v
//   vvp ta_tb_bubble.vvp
//   vvp ta_tb_bubble.vvp +vcd                     同时生成波形 ta_tb_bubble.vcd
//   vvp ta_tb_bubble.vvp +hex=路径/bubble.hex     机器码不在默认位置时指定路径
//
// 机器码默认从 ta/programs/bubble.hex 读取，路径相对于运行 vvp 时所在的目录。
//
// 每个用例：
//   1. 8 个 32 位有符号整数放入数据 RAM 的 0x020 .. 0x03C，完成字 0x0FC 清零
//   2. 复位后让 CPU 连续执行
//   3. 每个 dmem_we = 1 的上升沿检查写地址：只允许 0x020 .. 0x03C 的对齐字地址
//      和 0x0FC，写 0x0FC 的数据必须是 1
//   4. 完成字写入生效后核对 8 个结果是否为升序
//   5. 第 5000 个有效周期结束时仍未写完成字，判超时
`timescale 1ns/1ps

module ta_tb_bubble;

    localparam PARK       = 32'h0000006F;   // jal x0, 0
    localparam ARR_BASE   = 32'h00000020;
    localparam ARR_LAST   = 32'h0000003C;
    localparam DONE_ADDR  = 32'h000000FC;
    localparam MAX_CYCLES = 5000;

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
    reg [31:0] dmem [0:63];                 // 数据空间 0x000 .. 0x0FC

    assign imem_data  = imem[imem_addr[11:2]];
    assign dmem_rdata = dmem[dmem_addr[7:2]];

    always @(posedge clk) begin
        if (dmem_we === 1'b1 && dmem_addr[31:8] === 24'd0)
            dmem[dmem_addr[7:2]] <= dmem_wdata;
    end

    // ---------------- 用例数据 ----------------
    reg [31:0] arr  [0:7];                  // 输入
    reg [31:0] want [0:7];                  // 期望的升序结果

    task set8;
        input [31:0] a0;
        input [31:0] a1;
        input [31:0] a2;
        input [31:0] a3;
        input [31:0] a4;
        input [31:0] a5;
        input [31:0] a6;
        input [31:0] a7;
        begin
            arr[0] = a0; arr[1] = a1; arr[2] = a2; arr[3] = a3;
            arr[4] = a4; arr[5] = a5; arr[6] = a6; arr[7] = a7;
        end
    endtask

    // 在测试平台里把 arr 按有符号数排好，放进 want
    task sort_want;
        integer    m;
        integer    n;
        reg [31:0] tmp;
        begin
            for (m = 0; m < 8; m = m + 1)
                want[m] = arr[m];
            for (m = 0; m < 7; m = m + 1)
                for (n = 0; n < 7 - m; n = n + 1)
                    if ($signed(want[n + 1]) < $signed(want[n])) begin
                        tmp         = want[n];
                        want[n]     = want[n + 1];
                        want[n + 1] = tmp;
                    end
        end
    endtask

    // ---------------- 一个时钟周期 ----------------
    // 上升沿之前把写端口的值记下来，上升沿之后由 run_case 检查
    reg        s_we;
    reg [31:0] s_addr;
    reg [31:0] s_wdata;

    task tick;
        begin
            #5;
            s_we    = dmem_we;
            s_addr  = dmem_addr;
            s_wdata = dmem_wdata;
            clk = 1'b1;
            #5 clk = 1'b0;
        end
    endtask

    // ---------------- 运行一个用例 ----------------
    integer n_pass;
    integer n_total;

    task run_case;
        input [8*24-1:0] name;
        integer k;
        integer cycles;
        integer errs;
        reg     done;
        reg     addr_ok;
        begin
            sort_want;

            en       = 1'b1;
            rst      = 1'b1;
            dbg_addr = 5'd0;
            tick;
            rst      = 1'b0;

            for (k = 0; k < 64; k = k + 1)
                dmem[k] = 32'd0;
            for (k = 0; k < 8; k = k + 1)
                dmem[8 + k] = arr[k];           // 0x020 是第 8 个字

            cycles = 0;
            errs   = 0;
            done   = 1'b0;

            while (!done && errs == 0 && cycles < MAX_CYCLES) begin
                tick;
                cycles = cycles + 1;
                if (s_we === 1'b1) begin
                    if (s_addr === DONE_ADDR) begin
                        if (s_wdata === 32'h00000001) begin
                            done = 1'b1;
                        end else begin
                            errs = errs + 1;
                            $display("    cycle %0d: wrote %h to the done word 0x0FC, expected 00000001",
                                     cycles, s_wdata);
                        end
                    end else begin
                        // 地址里有 x 时比较结果也是 x，同样按不允许处理
                        addr_ok = (s_addr >= ARR_BASE && s_addr <= ARR_LAST && s_addr[1:0] == 2'b00);
                        if (addr_ok !== 1'b1) begin
                            errs = errs + 1;
                            $display("    cycle %0d: write to address %h is not allowed (data %h)",
                                     cycles, s_addr, s_wdata);
                        end
                    end
                end else if (s_we !== 1'b0) begin
                    errs = errs + 1;
                    $display("    cycle %0d: dmem_we = %b", cycles, s_we);
                end
            end

            if (errs == 0 && !done) begin
                errs = errs + 1;
                $display("    timeout: done word not written within %0d cycles (PC = %h)",
                         MAX_CYCLES, dbg_pc);
            end

            if (done) begin
                for (k = 0; k < 8; k = k + 1) begin
                    if (dmem[8 + k] !== want[k]) begin
                        errs = errs + 1;
                        $display("    data[0x%h] = %0d, expected %0d",
                                 ARR_BASE + 4 * k, $signed(dmem[8 + k]), $signed(want[k]));
                    end
                end
                if (dmem[63] !== 32'h00000001) begin
                    errs = errs + 1;
                    $display("    done word = %h after the write, expected 00000001", dmem[63]);
                end
            end

            n_total = n_total + 1;
            if (errs == 0) begin
                n_pass = n_pass + 1;
                $display("[PASS] %0s (%0d cycles)", name, cycles);
            end else begin
                $display("[FAIL] %0s", name);
            end
        end
    endtask

    reg [8*256-1:0] hexfile;
    integer         j;

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("ta_tb_bubble.vcd");
            $dumpvars(0, ta_tb_bubble);
        end

        clk      = 1'b0;
        rst      = 1'b0;
        en       = 1'b0;
        dbg_addr = 5'd0;
        n_pass   = 0;
        n_total  = 0;

        // ---------------- 装入排序机器码 ----------------
        for (j = 0; j < 1024; j = j + 1)
            imem[j] = 32'hxxxxxxxx;
        if (!$value$plusargs("hex=%s", hexfile))
            hexfile = "ta/programs/bubble.hex";
        $readmemh(hexfile, imem);
        if (imem[0] === 32'hxxxxxxxx) begin
            $display("ERROR: cannot load %0s. Run vvp from the package root, or pass +hex=<path>.", hexfile);
            $display("SUMMARY ta_tb_bubble passed=0 total=5");
            $finish;
        end
        for (j = 0; j < 1024; j = j + 1)
            if (imem[j] === 32'hxxxxxxxx)
                imem[j] = PARK;

        // ---------------- 公开用例 ----------------
        set8(3, -2, 7, 0, 3, -2, 1, 5);
        run_case("bubble_example");

        set8(8, 7, 6, 5, 4, 3, 2, 1);
        run_case("bubble_reversed");

        set8(-3, -1, 0, 2, 4, 6, 8, 10);
        run_case("bubble_sorted");

        set8(32'h7FFFFFFF, 32'h80000000, 0, -1, 1, 32'h80000001, 32'h7FFFFFFE, -5);
        run_case("bubble_extremes");

        set8(4, -4, 4, -4, 0, 4, -4, 0);
        run_case("bubble_duplicates");

        $display("SUMMARY ta_tb_bubble passed=%0d total=%0d", n_pass, n_total);
        $finish;
    end

endmodule
