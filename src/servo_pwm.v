`timescale 1ns / 1ps
// Hobby-servo PWM (e.g. SG90): 50 Hz, 1 ms pulse = locked, 2 ms pulse = open.
// Connect the servo signal wire to a Pmod pin (servo needs its own 5 V supply).
module servo_pwm #(
    parameter CLK_HZ = 100_000_000
)(
    input  wire clk,
    input  wire rst,
    input  wire door_open,
    output wire servo
);
    localparam PERIOD = CLK_HZ / 50;     // 20 ms
    localparam P_1MS  = CLK_HZ / 1000;   // 1 ms
    localparam P_2MS  = CLK_HZ / 500;    // 2 ms

    reg [31:0] cnt;
    always @(posedge clk) begin
        if (rst || cnt >= PERIOD - 1) cnt <= 32'd0;
        else                          cnt <= cnt + 32'd1;
    end

    assign servo = (cnt < (door_open ? P_2MS : P_1MS));
endmodule
