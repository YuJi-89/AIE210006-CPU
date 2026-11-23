`timescale 1ns/1ps
module regfile (
    input  wire        clk,
    input  wire        rst,
    input  wire [4:0]  raddr1,
    input  wire [4:0]  raddr2,
    input  wire        we,
    input  wire [4:0]  waddr,
    input  wire [31:0] wdata,
    input  wire [4:0]  dbg_addr,
    output wire [31:0] rdata1,
    output wire [31:0] rdata2,
    output wire [31:0] dbg_data
);
    // x0 is hardwired to zero, so only x1 through x31 need storage.
    reg [31:0] regs [1:31];
    integer i;

    always @(posedge clk) begin
        if (rst) begin
            for (i = 1; i <= 31; i = i + 1)
                regs[i] <= 32'd0;
        end else if (we && waddr != 5'd0) begin
            regs[waddr] <= wdata;
        end
    end

    assign rdata1   = (raddr1   == 5'd0) ? 32'd0 : regs[raddr1];
    assign rdata2   = (raddr2   == 5'd0) ? 32'd0 : regs[raddr2];
    assign dbg_data = (dbg_addr == 5'd0) ? 32'd0 : regs[dbg_addr];
endmodule
