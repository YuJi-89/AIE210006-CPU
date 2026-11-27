`timescale 1ns/1ps
// Physical top for the standard Terasic DE2 board linked by the course PDF.
// KEY0 is active-low. Green LEDs are active-high.
module de2_board_top (
    input  wire       CLOCK_50,
    input  wire       KEY0,
    input  wire [4:0] SW,
    output wire [2:0] LEDG
);
    wire [31:0] unused_debug_pc;

    de2_top #(
        .CLK_DIV_BIT(20),
        .IMEM_FILE("../../programs/app.hex")
    ) system (
        .board_clk(CLOCK_50),
        .reset(~KEY0),
        .run(1'b1),
        .switches(SW),
        .leds(LEDG),
        .debug_pc(unused_debug_pc)
    );
endmodule
