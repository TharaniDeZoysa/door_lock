`timescale 1ns / 1ps
// Door lock controller.
//
// States (keep these numbers in sync with door_lock_top.v):
//   0 LOCKED    waiting for a PIN and the ENTER button
//   1 CHECK     compare pin_in with the stored PIN (1 clock)
//   2 UNLOCKED  door open, auto re-lock after RELOCK_SEC seconds
//   3 WRONG     wrong PIN message for WRONG_SEC seconds
//   4 LOCKOUT   too many wrong tries, alarm for LOCKOUT_SEC seconds
//   5 SET_PIN   change-PIN mode (only reachable from UNLOCKED)
module door_lock_fsm #(
    parameter RELOCK_SEC  = 10,
    parameter LOCKOUT_SEC = 30,
    parameter SET_SEC     = 20,
    parameter WRONG_SEC   = 2,
    parameter MAX_TRIES   = 3,
    parameter [15:0] DEFAULT_PIN = 16'h1234
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        enter,      // debounced one-clock pulse
    input  wire        set_req,    // debounced one-clock pulse: change PIN
    input  wire        tick_1s,    // one-clock pulse every second
    input  wire [15:0] pin_in,     // PIN typed on the switches

    output reg  [2:0]  state,
    output reg  [2:0]  tries,      // wrong attempts so far
    output reg  [5:0]  timer,      // seconds left in the current state
    output wire        unlocked,
    output wire        alarm
);
    localparam LOCKED   = 3'd0,
               CHECK    = 3'd1,
               UNLOCKED = 3'd2,
               WRONG    = 3'd3,
               LOCKOUT  = 3'd4,
               SET_PIN  = 3'd5;

    reg [15:0] stored_pin;

    always @(posedge clk) begin
        if (rst) begin
            state      <= LOCKED;
            tries      <= 3'd0;
            timer      <= 6'd0;
            stored_pin <= DEFAULT_PIN;
        end else begin
            case (state)
                LOCKED: begin
                    if (enter) state <= CHECK;
                end

                CHECK: begin
                    if (pin_in == stored_pin) begin
                        state <= UNLOCKED;
                        tries <= 3'd0;
                        timer <= RELOCK_SEC;
                    end else if (tries == MAX_TRIES - 1) begin
                        state <= LOCKOUT;
                        tries <= MAX_TRIES;
                        timer <= LOCKOUT_SEC;
                    end else begin
                        state <= WRONG;
                        tries <= tries + 3'd1;
                        timer <= WRONG_SEC;
                    end
                end

                WRONG: begin
                    if (tick_1s) begin
                        if (timer <= 1) state <= LOCKED;
                        else            timer <= timer - 6'd1;
                    end
                end

                UNLOCKED: begin
                    if (set_req) begin
                        state <= SET_PIN;
                        timer <= SET_SEC;
                    end else if (tick_1s) begin
                        if (timer <= 1) state <= LOCKED;
                        else            timer <= timer - 6'd1;
                    end
                end

                SET_PIN: begin
                    if (enter) begin
                        stored_pin <= pin_in;      // save the new PIN
                        state      <= UNLOCKED;
                        timer      <= RELOCK_SEC;
                    end else if (tick_1s) begin
                        if (timer <= 1) state <= LOCKED;
                        else            timer <= timer - 6'd1;
                    end
                end

                LOCKOUT: begin
                    if (tick_1s) begin
                        if (timer <= 1) begin
                            state <= LOCKED;
                            tries <= 3'd0;
                        end else begin
                            timer <= timer - 6'd1;
                        end
                    end
                end

                default: state <= LOCKED;
            endcase
        end
    end

    assign unlocked = (state == UNLOCKED) || (state == SET_PIN);
    assign alarm    = (state == LOCKOUT);
endmodule
