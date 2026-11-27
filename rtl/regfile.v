`timescale 1ns/1ps
module regfile(input wire clk,rst,input wire [4:0] raddr1,raddr2,input wire we,input wire [4:0] waddr,input wire [31:0] wdata,input wire [4:0] dbg_addr,output wire [31:0] rdata1,rdata2,dbg_data);
 reg [31:0] regs[1:31];integer i;
 always @(posedge clk)begin if(rst)for(i=1;i<=31;i=i+1)regs[i]<=0;else if(we&&waddr!=0)regs[waddr]<=wdata;end
 assign rdata1=(raddr1==0)?0:regs[raddr1];assign rdata2=(raddr2==0)?0:regs[raddr2];assign dbg_data=(dbg_addr==0)?0:regs[dbg_addr];
endmodule
