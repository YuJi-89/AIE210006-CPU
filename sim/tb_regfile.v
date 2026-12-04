`timescale 1ns/1ps
module tb_regfile;
    reg clk, rst, we;
    reg [4:0] raddr1, raddr2, waddr, dbg_addr;
    reg [31:0] wdata;
    wire [31:0] rdata1, rdata2, dbg_data;

    integer regfile_checks;

    regfile u_regfile (
        .clk(clk), .rst(rst), .raddr1(raddr1), .raddr2(raddr2), .we(we),
        .waddr(waddr), .wdata(wdata), .dbg_addr(dbg_addr), .rdata1(rdata1),
        .rdata2(rdata2), .dbg_data(dbg_data)
    );

    task tick;
        begin
            #2 clk = 1;
            #2 clk = 0;
            #1;
        end
    endtask

    task check_reads;
        input [31:0] expected1, expected2, expected_dbg;
        begin
            #1;
            if ({rdata1, rdata2, dbg_data} !== {expected1, expected2, expected_dbg}) begin
                $display("FAIL: tb_regfile t=%0t clk=%b rst=%b we=%b waddr=%d wdata=%h",
                         $time, clk, rst, we, waddr, wdata);
                $display("  read x%0d/x%0d/x%0d got %h/%h/%h expected %h/%h/%h",
                         raddr1, raddr2, dbg_addr, rdata1, rdata2, dbg_data,
                         expected1, expected2, expected_dbg);
                $finish_and_return(1);
            end
            regfile_checks = regfile_checks + 1;
        end
    endtask

    function [31:0] stored_pattern;
        input [4:0] address;
        begin
            stored_pattern = (address == 0) ? 0 : (32'h81c00000 + address);
        end
    endfunction

    task test_regfile;
        integer i;
        begin
            raddr1 = 0; raddr2 = 0; dbg_addr = 0;
            check_reads(0, 0, 0);
            rst = 1;
            tick;
            rst = 0;

            // All three ports must see 7 until the rising edge writes 9.
            raddr1 = 5; raddr2 = 5; dbg_addr = 5;
            we = 1; waddr = 5; wdata = 7;
            check_reads(0, 0, 0);
            tick;
            wdata = 9;
            check_reads(7, 7, 7);
            $display("x5 before rising edge: rdata1=%0d rdata2=%0d dbg_data=%0d",
                     rdata1, rdata2, dbg_data);
            clk = 1;
            check_reads(9, 9, 9);
            $display("x5 after rising edge:  rdata1=%0d rdata2=%0d dbg_data=%0d",
                     rdata1, rdata2, dbg_data);
            // Changing data while clk is high or at the falling edge cannot write.
            wdata = 42;
            check_reads(9, 9, 9);
            clk = 0;
            check_reads(9, 9, 9);
            we = 0;
            tick;
            check_reads(9, 9, 9);

            we = 1; waddr = 0; wdata = 32'hffffffff;
            raddr1 = 0; raddr2 = 0; dbg_addr = 0;
            check_reads(0, 0, 0);
            tick;
            check_reads(0, 0, 0);

            for (i = 1; i < 32; i = i + 1) begin
                waddr = i; wdata = stored_pattern(waddr);
                tick;
            end
            we = 0;
            for (i = 0; i < 32; i = i + 1) begin
                raddr1 = i; raddr2 = i + 11; dbg_addr = 31 - i;
                check_reads(stored_pattern(raddr1), stored_pattern(raddr2),
                            stored_pattern(dbg_addr));
            end

            // Assert reset between edges while a write to x5 is pending.
            raddr1 = 5; raddr2 = 31; dbg_addr = 1;
            rst = 1; we = 1; waddr = 5; wdata = 32'hdeadbeef;
            check_reads(stored_pattern(5), stored_pattern(31), stored_pattern(1));
            tick;
            rst = 0; we = 0;
            for (i = 0; i < 32; i = i + 1) begin
                raddr1 = i; raddr2 = i + 11; dbg_addr = 31 - i;
                check_reads(0, 0, 0);
            end
        end
    endtask

    initial begin
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/tb_regfile.vcd");
            $dumpvars(1, tb_regfile);
        end
        regfile_checks = 0;
        clk = 0; rst = 0; we = 0; waddr = 0; wdata = 0;
        test_regfile;
        $display("PASS: tb_regfile (%0d three-port observations)", regfile_checks);
        $finish;
    end
endmodule
