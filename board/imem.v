`timescale 1ns/1ps
module imem #(parameter WORDS=64, parameter PROGRAM_WORDS=15,
             parameter INIT_FILE="programs/app.hex") (
    input wire [31:0] addr, output wire [31:0] rdata);
    reg [31:0] mem [0:WORDS-1]; integer i;
    initial begin
        for (i=0; i<WORDS; i=i+1) mem[i]=32'h00000013;
        $readmemh(INIT_FILE, mem, 0, PROGRAM_WORDS-1);
    end
    assign rdata=(addr[31:2]<WORDS)?mem[addr[31:2]]:32'h00000013;
endmodule
