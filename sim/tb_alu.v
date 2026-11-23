`timescale 1ns/1ps
module tb_alu;
    reg [31:0] a, b;
    reg [2:0] alu_op;
    wire [31:0] result;
    wire zero;
    integer alu_checks;

    alu u_alu (.a(a), .b(b), .alu_op(alu_op), .result(result), .zero(zero));

    task check_alu;
        input [2:0] op;
        input [31:0] lhs, rhs, expected;
        begin
            a = lhs;
            b = rhs;
            alu_op = op;
            #1;
            if (result !== expected || zero !== (expected == 32'd0)) begin
                $display("FAIL: tb_alu op=%b a=%h b=%h result=%h zero=%b expected=%h zero=%b",
                         op, lhs, rhs, result, zero, expected, (expected == 32'd0));
                $finish_and_return(1);
            end
            alu_checks = alu_checks + 1;
        end
    endtask

    task test_alu;
        begin
            check_alu(0, 15, 27, 42);
            check_alu(0, 32'hffffffff, 1, 0);
            check_alu(0, 32'h7fffffff, 1, 32'h80000000);
            check_alu(1, 9, 4, 5);
            check_alu(1, 4, 9, -5);
            check_alu(1, 42, 42, 0);
            check_alu(1, 32'h80000000, 1, 32'h7fffffff);
            check_alu(2, 32'haaaa5555, 32'h0f0ff0f0, 32'h0a0a5050);
            check_alu(2, 32'haaaa5555, 32'h5555aaaa, 0);
            check_alu(3, 32'haaaa5555, 32'h0f0ff0f0, 32'hafaff5f5);
            check_alu(3, 0, 0, 0);
            check_alu(4, -1, 1, 1);
            check_alu(4, 1, -1, 0);
            check_alu(4, -9, -4, 1);
            check_alu(4, 42, 42, 0);
            check_alu(4, 32'h80000000, 32'h7fffffff, 1);
            check_alu(4, 32'h7fffffff, 32'h80000000, 0);
            check_alu(0, 3, 4, 7);
            check_alu(5, -1, 1, 0);
            check_alu(0, 3, 4, 7);
            check_alu(6, -1, 1, 0);
            check_alu(0, 3, 4, 7);
            check_alu(7, -1, 1, 0);
        end
    endtask

    initial begin
        alu_checks = 0;
        test_alu;
        $display("PASS: tb_alu (%0d vectors)", alu_checks);
        $finish;
    end
endmodule
