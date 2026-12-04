`timescale 1ns/1ps
module cpu (
    input wire clk, rst, en,
    input wire [31:0] imem_data, dmem_rdata,
    input wire [4:0] dbg_addr,
    output wire [31:0] imem_addr, dmem_addr, dmem_wdata,
    output wire dmem_we,
    output wire [31:0] dbg_pc, dbg_data
);
    reg [31:0] pc;
    reg [2:0] alu_op;
    reg use_imm, reg_we, load_word, store_word, branch_eq, branch_ne;
    reg jump, load_upper;
    wire [31:0] imm, rs1_data, rs2_data, alu_b, alu_result;
    wire [31:0] pc_plus_four, pc_next, reg_wdata;
    wire alu_zero;
    wire [6:0] opcode;
    wire [2:0] funct3;
    wire [6:0] funct7;

    assign opcode = imem_data[6:0];
    assign funct3 = imem_data[14:12];
    assign funct7 = imem_data[31:25];
    assign imem_addr = pc;
    assign dbg_pc = pc;
    assign alu_b = use_imm ? imm : rs2_data;
    assign dmem_addr = alu_result;
    assign dmem_wdata = rs2_data;
    assign dmem_we = store_word && en && !rst;
    assign pc_plus_four = pc + 32'd4;
    assign pc_next = (jump || (branch_eq && alu_zero) ||
                     (branch_ne && !alu_zero)) ? pc + imm : pc_plus_four;
    assign reg_wdata = jump ? pc_plus_four :
                       load_upper ? imm :
                       load_word ? dmem_rdata : alu_result;

    regfile registers (
        .clk(clk), .rst(rst),
        .raddr1(imem_data[19:15]), .raddr2(imem_data[24:20]),
        .we(reg_we && en && !rst), .waddr(imem_data[11:7]),
        .wdata(reg_wdata), .dbg_addr(dbg_addr),
        .rdata1(rs1_data), .rdata2(rs2_data), .dbg_data(dbg_data)
    );
    imm_gen immediate (.instr(imem_data), .imm(imm));
    alu arithmetic (.a(rs1_data), .b(alu_b), .alu_op(alu_op),
                    .result(alu_result), .zero(alu_zero));

    always @* begin
        alu_op = 3'b000;
        use_imm = 1'b0;
        reg_we = 1'b0;
        load_word = 1'b0;
        store_word = 1'b0;
        branch_eq = 1'b0;
        branch_ne = 1'b0;
        jump = 1'b0;
        load_upper = 1'b0;
        case (opcode)
            7'h33: begin
                case ({funct7, funct3})
                    {7'h00, 3'h0}: begin reg_we = 1'b1; alu_op = 3'b000; end
                    {7'h20, 3'h0}: begin reg_we = 1'b1; alu_op = 3'b001; end
                    {7'h00, 3'h7}: begin reg_we = 1'b1; alu_op = 3'b010; end
                    {7'h00, 3'h6}: begin reg_we = 1'b1; alu_op = 3'b011; end
                    {7'h00, 3'h2}: begin reg_we = 1'b1; alu_op = 3'b100; end
                    default: begin end
                endcase
            end
            7'h13: if (funct3 == 3'h0) begin
                reg_we = 1'b1; use_imm = 1'b1;
            end
            7'h03: if (funct3 == 3'h2) begin
                reg_we = 1'b1; use_imm = 1'b1; load_word = 1'b1;
            end
            7'h23: if (funct3 == 3'h2) begin
                use_imm = 1'b1; store_word = 1'b1;
            end
            7'h63: begin
                alu_op = 3'b001;
                if (funct3 == 3'h0) branch_eq = 1'b1;
                if (funct3 == 3'h1) branch_ne = 1'b1;
            end
            7'h6f: begin reg_we = 1'b1; jump = 1'b1; end
            7'h37: begin reg_we = 1'b1; load_upper = 1'b1; end
            default: begin end
        endcase
    end

    always @(posedge clk) begin
        if (rst) pc <= 32'd0;
        else if (en) pc <= pc_next;
    end
endmodule