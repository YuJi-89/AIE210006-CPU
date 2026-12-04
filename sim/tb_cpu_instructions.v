`timescale 1ns/1ps
module tb_cpu_instructions;
    reg clk, rst, en;
    reg [4:0] dbg_addr;
    reg [31:0] rom [0:31];
    reg [31:0] ram [0:31];
    wire [31:0] imem_addr, dmem_addr, dmem_wdata, dbg_pc, dbg_data;
    wire dmem_we;
    wire [31:0] imem_data, dmem_rdata;
    integer i, writes;
    assign imem_data = rom[imem_addr[6:2]];
    assign dmem_rdata = ram[dmem_addr[6:2]];
    cpu dut(.clk(clk), .rst(rst), .en(en), .imem_data(imem_data),
        .dmem_rdata(dmem_rdata), .dbg_addr(dbg_addr),
        .imem_addr(imem_addr), .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata), .dmem_we(dmem_we),
        .dbg_pc(dbg_pc), .dbg_data(dbg_data));
    always @(posedge clk) if (dmem_we) begin
        if (dmem_addr !== 32'd32) $fatal(1,"bad store address");
        ram[dmem_addr[6:2]] <= dmem_wdata;
        writes = writes + 1;
    end
    function [31:0] rtype;
        input [6:0] f7; input [4:0] rs2, rs1, rd; input [2:0] f3;
        begin rtype = {f7,rs2,rs1,f3,rd,7'h33}; end
    endfunction
    function [31:0] itype;
        input [11:0] imm; input [4:0] rs1,rd; input [2:0] f3; input [6:0] op;
        begin itype = {imm,rs1,f3,rd,op}; end
    endfunction
    function [31:0] stype;
        input [11:0] imm; input [4:0] rs2,rs1;
        begin stype = {imm[11:5],rs2,rs1,3'h2,imm[4:0],7'h23}; end
    endfunction
    function [31:0] btype;
        input [12:0] off; input [4:0] rs2,rs1; input [2:0] f3;
        begin btype = {off[12],off[10:5],rs2,rs1,f3,
                       off[4:1],off[11],7'h63}; end
    endfunction
    function [31:0] jtype;
        input [20:0] off; input [4:0] rd;
        begin jtype = {off[20],off[10:1],off[11],off[19:12],rd,7'h6f}; end
    endfunction
    task tick;
        begin #5 clk=1; #1 clk=0; #1; end
    endtask
    task check_reg;
        input [4:0] addr; input [31:0] expected;
        begin
            dbg_addr=addr; #1;
            if (dbg_data !== expected)
                $fatal(1,"x%0d got %h expected %h",addr,dbg_data,expected);
        end
    endtask
    initial begin
        clk=0; rst=1; en=0; dbg_addr=0; writes=0;
        for(i=0;i<32;i=i+1) begin
            rom[i]=32'h0000006f;
            ram[i]=0;
        end
        rom[0]=itype(12'd5,0,1,0,7'h13);
        rom[1]=itype(12'hffe,0,2,0,7'h13);
        rom[2]=rtype(0,2,1,3,0);
        rom[3]=rtype(7'h20,2,1,4,0);
        rom[4]=rtype(0,4,1,5,7);
        rom[5]=rtype(0,1,2,6,6);
        rom[6]=rtype(0,1,2,7,2);
        rom[7]={20'h12345,5'd8,7'h37};
        rom[8]=stype(12'd32,4,0);
        rom[9]=itype(12'd32,0,9,2,7'h03);
        rom[10]=btype(13'd8,4,9,0);
        rom[11]=itype(12'd1,0,10,0,7'h13);
        rom[12]=btype(13'd8,2,9,1);
        rom[13]=itype(12'd2,0,10,0,7'h13);
        rom[14]=btype(13'd8,2,9,0);
        rom[15]=btype(13'd8,4,9,1);
        rom[16]=jtype(21'd8,11);
        rom[17]=itype(12'd3,0,10,0,7'h13);
        rom[18]=itype(12'd1,0,12,0,7'h13);
        rom[19]=jtype(-21'd4,13); // jal x13,-4: PC 76 -> 72, link 80
        tick;
        rst=0; en=1;
        for(i=0;i<17;i=i+1) tick;
        if(dbg_pc !== 32'd72) $fatal(1,"backward jal target %d",dbg_pc);
        check_reg(13,80);
        for(i=0;i<7;i=i+1) tick;
        if(dbg_pc !== 32'd76) $fatal(1,"final PC %d",dbg_pc);
        if(writes !== 1 || ram[8] !== 7) $fatal(1,"store/load");
        check_reg(1,5); check_reg(2,32'hfffffffe);
        check_reg(3,3); check_reg(4,7); check_reg(5,5);
        check_reg(6,32'hffffffff); check_reg(7,1);
        check_reg(8,32'h12345000); check_reg(9,7);
        check_reg(10,0); check_reg(11,68); check_reg(12,1); check_reg(13,80);
        check_reg(0,0);
        $display("PASS: tb_cpu_instructions (12 instructions, branch paths, backward jal, byte address)");
        $finish;
    end
endmodule
