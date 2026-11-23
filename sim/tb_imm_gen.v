`timescale 1ns/1ps
module tb_imm_gen;
    reg [31:0] instr;
    wire [31:0] imm;
    integer imm_checks;

    imm_gen u_imm_gen (.instr(instr), .imm(imm));

    task check_imm;
        input [31:0] instruction, expected;
        begin
            instr = instruction;
            #1;
            if (imm !== expected) begin
                $display("FAIL: tb_imm_gen instr=%h op=%h got=%h expected=%h",
                         instruction, instruction[6:0], imm, expected);
                $finish_and_return(1);
            end
            imm_checks = imm_checks + 1;
        end
    endtask

    // Encode from a known signed byte offset, then compare the decoded result
    // with that original number. Fill unused fields with nonzero patterns.
    function [31:0] encode_b;
        input [12:0] offset;
        begin
            encode_b = {offset[12], offset[10:5], 5'd9, 5'd4, 3'b001,
                        offset[4:1], offset[11], 7'h63};
        end
    endfunction

    function [31:0] encode_j;
        input [20:0] offset;
        begin
            encode_j = {offset[20], offset[10:1], offset[11], offset[19:12],
                        5'd17, 7'h6f};
        end
    endfunction

    task test_imm;
        integer value, op;
        begin
            // Fixed machine words with independent expected values.
            check_imm(32'hfff00093, -1);      // addi x1,x0,-1
            check_imm(32'h80002103, -2048);   // lw x2,-2048(x0)
            check_imm(32'hfe312e23, -4);      // sw x3,-4(x2)
            check_imm(32'hfe000ee3, -4);      // beq x0,x0,-4
            check_imm(32'hffdff0ef, -4);      // jal x1,-4
            check_imm(32'habcde137, 32'habcde000);

            // Exhaust each 12-bit immediate for both I opcodes and S.
            // The I-type words deliberately use different funct3 values.
            for (value = -2048; value <= 2047; value = value + 1) begin
                check_imm({value[11:0], 5'd8, 3'b000, 5'd7, 7'h13}, value);
                check_imm({value[11:0], 5'd6, 3'b111, 5'd9, 7'h03}, value);
                check_imm({value[11:5], 5'd27, 5'd2, 3'b010, value[4:0], 7'h23}, value);
            end
            for (value = -4096; value <= 4094; value = value + 2)
                check_imm(encode_b(value), value);

            check_imm(encode_j(-1048576), -1048576);
            check_imm(encode_j(1048574), 1048574);
            check_imm(encode_j(0), 0);
            for (value = 1; value < 20; value = value + 1) begin
                check_imm(encode_j(1 << value), 1 << value);
                check_imm(encode_j(-(1 << value)), -(1 << value));
            end
            check_imm(32'h00000fb7, 0);
            check_imm(32'hffffffb7, 32'hfffff000);
            for (value = 12; value < 32; value = value + 1)
                check_imm((32'd1 << value) | 32'hfb7, 32'd1 << value);

            for (op = 0; op < 128; op = op + 1)
                case (op)
                    7'h13, 7'h03, 7'h23, 7'h63, 7'h37, 7'h6f: ;
                    default: begin
                        check_imm(32'h5a5a5037, 32'h5a5a5000);
                        check_imm({25'h1ffffff, op[6:0]}, 0);
                    end
                endcase
        end
    endtask

    initial begin
        imm_checks = 0;
        test_imm;
        $display("PASS: tb_imm_gen (%0d vectors)", imm_checks);
        $finish;
    end
endmodule
