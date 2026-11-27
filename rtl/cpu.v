`timescale 1ns/1ps
module cpu(input wire clk,rst,en,input wire [31:0] imem_data,dmem_rdata,input wire [4:0] dbg_addr,output wire [31:0] imem_addr,dmem_addr,dmem_wdata,output wire dmem_we,output wire [31:0] dbg_pc,dbg_data);
 reg [31:0] pc;reg [2:0] alu_op;reg use_imm,reg_we,load_word,store_word,branch_eq,branch_ne,jump,load_upper;
 wire [31:0] imm,rs1_data,rs2_data,alu_b,alu_result,pc4,pc_next,reg_wdata;wire alu_zero;wire [6:0] opcode;wire [2:0] funct3;wire [6:0] funct7;
 assign opcode=imem_data[6:0];assign funct3=imem_data[14:12];assign funct7=imem_data[31:25];assign imem_addr=pc;assign dbg_pc=pc;
 assign alu_b=use_imm?imm:rs2_data;assign dmem_addr=alu_result;assign dmem_wdata=rs2_data;assign dmem_we=store_word&&en&&!rst;assign pc4=pc+4;
 assign pc_next=(jump||(branch_eq&&alu_zero)||(branch_ne&&!alu_zero))?pc+imm:pc4;assign reg_wdata=jump?pc4:load_upper?imm:load_word?dmem_rdata:alu_result;
 regfile rf(.clk(clk),.rst(rst),.raddr1(imem_data[19:15]),.raddr2(imem_data[24:20]),.we(reg_we&&en&&!rst),.waddr(imem_data[11:7]),.wdata(reg_wdata),.dbg_addr(dbg_addr),.rdata1(rs1_data),.rdata2(rs2_data),.dbg_data(dbg_data));
 imm_gen ig(.instr(imem_data),.imm(imm));alu al(.a(rs1_data),.b(alu_b),.alu_op(alu_op),.result(alu_result),.zero(alu_zero));
 always @* begin alu_op=0;use_imm=0;reg_we=0;load_word=0;store_word=0;branch_eq=0;branch_ne=0;jump=0;load_upper=0;
  case(opcode)7'h33:case({funct7,funct3}){7'h00,3'h0}:begin reg_we=1;alu_op=0;end {7'h20,3'h0}:begin reg_we=1;alu_op=1;end {7'h00,3'h7}:begin reg_we=1;alu_op=2;end {7'h00,3'h6}:begin reg_we=1;alu_op=3;end {7'h00,3'h2}:begin reg_we=1;alu_op=4;end default:begin end endcase
   7'h13:if(funct3==0)begin reg_we=1;use_imm=1;end 7'h03:if(funct3==2)begin reg_we=1;use_imm=1;load_word=1;end
   7'h23:if(funct3==2)begin use_imm=1;store_word=1;end 7'h63:begin alu_op=1;if(funct3==0)branch_eq=1;if(funct3==1)branch_ne=1;end
   7'h6f:begin reg_we=1;jump=1;end 7'h37:begin reg_we=1;load_upper=1;end default:begin end endcase end
 always @(posedge clk)begin if(rst)pc<=0;else if(en)pc<=pc_next;end
endmodule
