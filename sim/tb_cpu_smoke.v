`timescale 1ns/1ps
module tb_cpu_smoke;
    reg clk, rst, en;
    reg [4:0] dbg_addr;
    reg [31:0] imem_data;
    wire [31:0] imem_addr, dmem_addr, dmem_wdata, dbg_pc, dbg_data;
    wire dmem_we;
    reg [31:0] data_word;
    cpu dut(.clk(clk), .rst(rst), .en(en), .imem_data(imem_data),
            .dmem_rdata(data_word), .dbg_addr(dbg_addr),
            .imem_addr(imem_addr), .dmem_addr(dmem_addr),
            .dmem_wdata(dmem_wdata), .dmem_we(dmem_we),
            .dbg_pc(dbg_pc), .dbg_data(dbg_data));
    always @* begin
        case (imem_addr)
            32'd0: imem_data = 32'h00500093; // addi x1,x0,5
            32'd4: imem_data = 32'h00102023; // sw x1,0(x0)
            default: imem_data = 32'h0000006f; // jal x0,0
        endcase
    end
    always @(posedge clk)
        if (dmem_we) data_word <= dmem_wdata;
    task tick;
        begin
            #5 clk = 1;
            #1;
            clk = 0;
            #1;
        end
    endtask
    initial begin
        clk = 0; rst = 1; en = 0; dbg_addr = 5'd1; data_word = 0;
        tick;
        if (dbg_pc !== 0 || dbg_data !== 0 || dmem_we !== 0) $fatal(1,"reset");
        rst = 0; en = 0;
        tick;
        if (dbg_pc !== 0 || dbg_data !== 0) $fatal(1,"pause register write");
        en = 1;
        tick;
        if (dbg_pc !== 4 || dbg_data !== 5) $fatal(1,"addi");
        en = 0; #1;
        if (dmem_we !== 0) $fatal(1,"pause write enable");
        tick;
        if (dbg_pc !== 4 || data_word !== 0) $fatal(1,"pause state");
        en = 1; #1;
        if (dmem_we !== 1 || dmem_addr !== 0 || dmem_wdata !== 5)
            $fatal(1,"store request");
        tick;
        if (dbg_pc !== 8 || data_word !== 5) $fatal(1,"store completion");
        rst = 1; #1;
        if (dmem_we !== 0) $fatal(1,"reset write enable");
        tick;
        if (dbg_pc !== 0 || dbg_data !== 0) $fatal(1,"reset priority");
        $display("PASS: tb_cpu_smoke (reset, paused register write, addi, paused sw)");
        $finish;
    end
endmodule
