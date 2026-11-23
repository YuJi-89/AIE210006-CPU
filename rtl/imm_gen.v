`timescale 1ns/1ps
module imm_gen (
    input  wire [31:0] instr,
    output reg  [31:0] imm
);
    always @* begin
        case (instr[6:0])
            7'h13, 7'h03: // I: addi, lw
                imm = {{20{instr[31]}}, instr[31:20]};
            7'h23:        // S: sw
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            7'h63:        // B: beq, bne; byte offset, bit 0 is implicit
                imm = {{19{instr[31]}}, instr[31], instr[7],
                       instr[30:25], instr[11:8], 1'b0};
            7'h37:        // U: lui
                imm = {instr[31:12], 12'b0};
            7'h6f:        // J: jal; byte offset, bit 0 is implicit
                imm = {{11{instr[31]}}, instr[31], instr[19:12],
                       instr[20], instr[30:21], 1'b0};
            default:
                imm = 32'd0;
        endcase
    end
endmodule
