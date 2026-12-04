`timescale 1ns/1ps
module dmem_mmio #(parameter WORDS=64) (
    input wire clk,rst,input wire [31:0] addr,wdata,input wire we,
    input wire [4:0] switch_value,output reg [2:0] led_value,output reg [31:0] rdata);
    localparam SWITCH_ADDR=32'h00000100, LED_ADDR=32'h00000104;
    reg [31:0] ram [0:WORDS-1]; integer i;
    always @* begin
        if(addr==SWITCH_ADDR) rdata={27'd0,switch_value};
        else if((addr[1:0]==0)&&(addr[31:2]<WORDS)) rdata=ram[addr[31:2]];
        else rdata=32'd0;
    end
    always @(posedge clk) begin
        if(rst) begin
            led_value<=3'b000;
            for(i=0;i<WORDS;i=i+1) ram[i]<=32'd0;
        end else if(we) begin
            if(addr==LED_ADDR) led_value<=wdata[2:0];
            else if((addr[1:0]==0)&&(addr[31:2]<WORDS)) ram[addr[31:2]]<=wdata;
        end
    end
endmodule
