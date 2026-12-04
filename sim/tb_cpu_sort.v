`timescale 1ns/1ps
module tb_cpu_sort;
    reg clk, rst, en;
    reg [4:0] dbg_addr;
    reg [31:0] rom [0:31];
    reg [31:0] ram [0:63];
    reg [31:0] expected [0:7];
    reg [31:0] temp;
    wire [31:0] imem_addr, dmem_addr, dmem_wdata, dbg_pc, dbg_data;
    wire dmem_we;
    wire [31:0] imem_data, dmem_rdata;
    integer i,j,testno,cycles,completed,writes;
    assign imem_data = rom[imem_addr[6:2]];
    assign dmem_rdata = ram[dmem_addr[7:2]];
    cpu dut(.clk(clk),.rst(rst),.en(en),.imem_data(imem_data),
        .dmem_rdata(dmem_rdata),.dbg_addr(dbg_addr),
        .imem_addr(imem_addr),.dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata),.dmem_we(dmem_we),
        .dbg_pc(dbg_pc),.dbg_data(dbg_data));
    always @(posedge clk) if(dmem_we) begin
        if (dmem_addr == 32'hfc) begin
            if(dmem_wdata !== 32'd1) $fatal(1,"bad completion word");
            completed = 1;
        end else if(dmem_addr < 32'h20 || dmem_addr > 32'h3c ||
                    dmem_addr[1:0] != 0)
            $fatal(1,"illegal write address %h",dmem_addr);
        ram[dmem_addr[7:2]] <= dmem_wdata;
        writes = writes + 1;
    end
    function [31:0] rtype;
        input [6:0] f7; input [4:0] rs2,rs1,rd; input [2:0] f3;
        begin rtype={f7,rs2,rs1,f3,rd,7'h33}; end
    endfunction
    function [31:0] itype;
        input [11:0] imm; input [4:0] rs1,rd; input [2:0] f3; input [6:0] op;
        begin itype={imm,rs1,f3,rd,op}; end
    endfunction
    function [31:0] stype;
        input [11:0] imm; input [4:0] rs2,rs1;
        begin stype={imm[11:5],rs2,rs1,3'h2,imm[4:0],7'h23}; end
    endfunction
    function [31:0] btype;
        input [12:0] off; input [4:0] rs2,rs1; input [2:0] f3;
        begin btype={off[12],off[10:5],rs2,rs1,f3,
                     off[4:1],off[11],7'h63}; end
    endfunction
    function [31:0] jtype;
        input [20:0] off; input [4:0] rd;
        begin jtype={off[20],off[10:1],off[11],off[19:12],rd,7'h6f}; end
    endfunction
    task tick;
        begin #5 clk=1; #1 clk=0; #1; end
    endtask
    initial begin
        clk=0; rst=0; en=0; dbg_addr=0; completed=0; writes=0;
        for(i=0;i<32;i=i+1) rom[i]=32'h0000006f;
        rom[0]=itype(12'd32,0,1,0,7'h13);
        rom[1]=itype(12'd252,0,3,0,7'h13);
        rom[2]=itype(12'd7,0,4,0,7'h13);
        rom[3]=itype(12'd0,1,6,0,7'h13);
        rom[4]=itype(12'd0,4,7,0,7'h13);
        rom[5]=itype(12'd0,6,8,2,7'h03);
        rom[6]=itype(12'd4,6,9,2,7'h03);
        rom[7]=rtype(0,8,9,10,2);
        rom[8]=btype(13'd12,0,10,0);
        rom[9]=stype(12'd0,9,6);
        rom[10]=stype(12'd4,8,6);
        rom[11]=itype(12'd4,6,6,0,7'h13);
        rom[12]=itype(12'hfff,7,7,0,7'h13);
        rom[13]=btype(-13'd32,0,7,1);
        rom[14]=itype(12'hfff,4,4,0,7'h13);
        rom[15]=btype(-13'd48,0,4,1);
        rom[16]=itype(12'd1,0,11,0,7'h13);
        rom[17]=stype(12'd0,11,3);
        rom[18]=jtype(21'd0,0);
        for(testno=0;testno<5;testno=testno+1) begin
            for(i=0;i<64;i=i+1) ram[i]=0;
            for(i=0;i<8;i=i+1) begin
                case(testno)
                    0: case(i)
                        0: temp=3; 1: temp=-2; 2: temp=7; 3: temp=0;
                        4: temp=3; 5: temp=-2; 6: temp=1; default: temp=5;
                    endcase
                    1: temp=8-i;
                    2: temp=i+1;
                    3: temp=i-4;
                    default: temp=3;
                endcase
                ram[8+i]=temp;
                expected[i]=temp;
            end
            for(i=0;i<8;i=i+1)
                for(j=0;j<7;j=j+1)
                    if($signed(expected[j]) > $signed(expected[j+1])) begin
                        temp=expected[j]; expected[j]=expected[j+1];
                        expected[j+1]=temp;
                    end
            completed=0; writes=0; rst=1; en=0; tick;
            rst=0; en=1; cycles=0;
            while(completed == 0 && cycles < 5000) begin
                tick; cycles=cycles+1;
            end
            if(completed == 0 || ram[63] !== 1)
                $fatal(1,"case %0d timeout",testno);
            for(i=0;i<8;i=i+1)
                if(ram[8+i] !== expected[i])
                    $fatal(1,"case %0d index %0d got %h expected %h",
                           testno,i,ram[8+i],expected[i]);
            $display("PASS: sort case %0d (%0d cycles, %0d writes)",
                     testno,cycles,writes);
        end
        $finish;
    end
endmodule