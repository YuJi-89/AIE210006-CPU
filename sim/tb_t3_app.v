`timescale 1ns/1ps
module tb_t3_app;
 reg board_clk,reset,run; reg [4:0] switches; wire [2:0] leds;
 wire [31:0] debug_pc; integer errors;
 de2_top #(.CLK_DIV_BIT(0),.IMEM_FILE("programs/app.hex")) dut(
  .board_clk(board_clk),.reset(reset),.run(run),.switches(switches),
  .leds(leds),.debug_pc(debug_pc));
 always #5 board_clk=~board_clk;
 task wait_led; input [2:0] expected; input [255:0] name; integer cycles;
  begin cycles=0; while((leds!==expected)&&(cycles<100)) begin @(posedge board_clk); cycles=cycles+1; end
   if(leds!==expected) begin $display("FAIL: %0s expected=%03b got=%03b pc=%08x",name,expected,leds,debug_pc);errors=errors+1;end
   else $display("PASS: %0s input=%0d LED=%03b cycles=%0d",name,switches,leds,cycles);
  end endtask
 initial begin
  $dumpfile("build/t3_app.vcd");
  $dumpvars(0,tb_t3_app);
  board_clk=0;reset=1;run=1;switches=3;errors=0;
  repeat(4) @(posedge board_clk); reset=0;
  wait_led(3'b001,"less-than case"); switches=7; wait_led(3'b010,"equal boundary case");
  switches=12; wait_led(3'b100,"greater-than case"); switches=3; wait_led(3'b001,"repeat operation");
  reset=1;repeat(3) @(posedge board_clk);
  if(leds!==0) begin $display("FAIL: reset LED=%03b",leds);errors=errors+1;end else $display("PASS: reset clears LEDs");
  if(errors==0)$display("PASS: T3 application all checks passed");else $fatal(1,"T3 application errors=%0d",errors);
  $finish; end
endmodule
