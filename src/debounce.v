`timescale 1ns / 1ps
// Button debouncer: synchronises the input, waits until it is stable for
// STABLE_CYCLES clock cycles, then outputs a clean level and a 1-clock pulse
// on the rising edge.  100 MHz clock: 1_000_000 cycles = 10 ms.
module debounce #(
    parameter STABLE_CYCLES = 1_000_000
)(
    input  wire clk,
    input  wire rst,
    input  wire btn_in,     // raw, asynchronous button
    output reg  level,      // debounced level
    output wire pulse       // one clock wide, on press
);
    reg [1:0]  sync;
    reg [31:0] cnt;
    reg        level_d;

    always @(posedge clk) begin
        if (rst) begin
            sync    <= 2'b00;
            cnt     <= 32'd0;
            level   <= 1'b0;
            level_d <= 1'b0;
        end else begin
            sync    <= {sync[0], btn_in};
            level_d <= level;
            if (sync[1] == level) begin
                cnt <= 32'd0;                 // input agrees with output
            end else if (cnt >= STABLE_CYCLES - 1) begin
                level <= sync[1];             // input stable long enough
                cnt   <= 32'd0;
            end else begin
                cnt <= cnt + 32'd1;
            end
        end
    end

    assign pulse = level & ~level_d;
endmodule
