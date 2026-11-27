`timescale 1ns/1ps
// Logical top only. Physical pin names/assignments require the exact lab DE2 manual.
module de2_top #(parameter CLK_DIV_BIT=23,parameter IMEM_FILE="programs/app.hex") (
    input wire board_clk,reset,run,input wire [4:0] switches,
    output wire [2:0] leds,output wire [31:0] debug_pc);
    reg [CLK_DIV_BIT:0] divider; wire cpu_enable;
    wire [31:0] imem_addr,imem_data,dmem_addr,dmem_wdata,dmem_rdata,unused_dbg_data;
    wire dmem_we;
    always @(posedge board_clk) begin
        if(reset) divider<={(CLK_DIV_BIT+1){1'b0}}; else divider<=divider+1'b1;
    end
    // Keep the physical clock on all sequential logic. The divider creates a
    // one-cycle enable pulse, avoiding a generated-clock/reset deadlock.
    assign cpu_enable=run&&(divider=={(CLK_DIV_BIT+1){1'b0}});
    cpu core(.clk(board_clk),.rst(reset),.en(cpu_enable),.imem_data(imem_data),
      .dmem_rdata(dmem_rdata),.dbg_addr(5'd0),.imem_addr(imem_addr),
      .dmem_addr(dmem_addr),.dmem_wdata(dmem_wdata),.dmem_we(dmem_we),
      .dbg_pc(debug_pc),.dbg_data(unused_dbg_data));
    imem #(.INIT_FILE(IMEM_FILE)) program_memory(.addr(imem_addr),.rdata(imem_data));
    dmem_mmio data_and_io(.clk(board_clk),.rst(reset),.addr(dmem_addr),
      .wdata(dmem_wdata),.we(dmem_we),.switch_value(switches),
      .led_value(leds),.rdata(dmem_rdata));
endmodule
