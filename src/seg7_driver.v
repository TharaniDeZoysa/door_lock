`timescale 1ns / 1ps
// Multiplexed driver for the 8-digit 7-segment display of the Nexys A7.
// pat holds 8 bits per digit: {dp, g, f, e, d, c, b, a}, active LOW
// (0 = segment lit).  Digit 0 is the right-most digit (AN0).
// Refresh: each digit is selected for 2^14 clocks, full scan about 763 Hz at 100 MHz.
module seg7_driver (
    input  wire        clk,
    input  wire        rst,
    input  wire [63:0] pat,
    output wire [6:0]  seg,     // seg[0] = CA ... seg[6] = CG
    output wire        dp,
    output wire [7:0]  an       // active LOW digit enables
);
    reg [16:0] cnt;
    always @(posedge clk) begin
        if (rst) cnt <= 17'd0;
        else     cnt <= cnt + 17'd1;
    end

    wire [2:0] sel  = cnt[16:14];
    wire [7:0] dbyte = pat[sel*8 +: 8];

    assign seg = dbyte[6:0];
    assign dp  = dbyte[7];
    assign an  = ~(8'b0000_0001 << sel);
endmodule
