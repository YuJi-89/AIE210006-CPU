`timescale 1ns/1ps
module alu(input wire [31:0] a,b,input wire [2:0] alu_op,output reg [31:0] result,output wire zero);
 always @* case(alu_op) 0:result=a+b;1:result=a-b;2:result=a&b;3:result=a|b;4:result=($signed(a)<$signed(b))?1:0;default:result=0;endcase
 assign zero=(result==0);
endmodule
