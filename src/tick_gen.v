`timescale 1ns / 1ps
// Produces a one-clock-wide pulse once per second (every CLK_HZ clocks).
module tick_gen #(
    parameter CLK_HZ = 100_000_000
)(
    input  wire clk,
    input  wire rst,
    output reg  tick_1s
);
    reg [31:0] cnt;

    always @(posedge clk) begin
        if (rst) begin
            cnt     <= 32'd0;
            tick_1s <= 1'b0;
        end else if (cnt == CLK_HZ - 1) begin
            cnt     <= 32'd0;
            tick_1s <= 1'b1;
        end else begin
            cnt     <= cnt + 32'd1;
            tick_1s <= 1'b0;
        end
    end
endmodule
