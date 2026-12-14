`timescale 1ns / 1ps
// FPGA-Based Digital Security Door Lock - top level for Digilent Nexys A7.
//
//   SW[15:0]  PIN (4 hex digits, SW[15:12] = first digit ... SW[3:0] = last)
//   BTNC      ENTER  (check PIN / confirm new PIN)
//   BTNU      CHANGE PIN (only works while the door is unlocked)
//   CPU RESET (active low) resets the system, PIN returns to DEFAULT_PIN (1234)
//
//   LED16 green = unlocked, red = locked   LED17 red = wrong PIN / alarm
//   LED[15:0]   mirror the switches (flash during lockout)
//   7-segment   left half = message, right half = typed PIN or seconds left
//   BUZZER      Pmod JA1   SERVO  Pmod JA2 (both optional)
module door_lock_top #(
    parameter CLK_HZ          = 100_000_000,
    parameter DEBOUNCE_CYCLES = 1_000_000,    // 10 ms at 100 MHz
    parameter RELOCK_SEC      = 10,
    parameter LOCKOUT_SEC     = 30,
    parameter SET_SEC         = 20,
    parameter WRONG_SEC       = 2
)(
    input  wire        CLK100MHZ,
    input  wire        CPU_RESETN,
    input  wire [15:0] SW,
    input  wire        BTNC,
    input  wire        BTNU,
    output wire [15:0] LED,
    output wire        LED16_R,
    output wire        LED16_G,
    output wire        LED17_R,
    output wire        LED17_G,
    output wire [6:0]  SEG,
    output wire        DP,
    output wire [7:0]  AN,
    output wire        BUZZER,
    output wire        SERVO
);
    wire clk = CLK100MHZ;

    // ---------------- reset and input synchronisers ----------------
    reg [1:0] rst_sr = 2'b11;
    always @(posedge clk) rst_sr <= {rst_sr[0], ~CPU_RESETN};
    wire rst = rst_sr[1];

    reg [15:0] sw_m, sw_s;
    always @(posedge clk) begin
        sw_m <= SW;
        sw_s <= sw_m;
    end

    // ---------------- buttons ----------------
    wire enter_pulse, set_pulse;

    debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) u_db_enter (
        .clk(clk), .rst(rst), .btn_in(BTNC), .level(), .pulse(enter_pulse));

    debounce #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) u_db_set (
        .clk(clk), .rst(rst), .btn_in(BTNU), .level(), .pulse(set_pulse));

    // ---------------- 1 second tick ----------------
    wire tick_1s;
    tick_gen #(.CLK_HZ(CLK_HZ)) u_tick (.clk(clk), .rst(rst), .tick_1s(tick_1s));

    // ---------------- controller ----------------
    wire [2:0] state, tries;
    wire [5:0] timer;
    wire       unlocked, alarm;

    door_lock_fsm #(
        .RELOCK_SEC(RELOCK_SEC), .LOCKOUT_SEC(LOCKOUT_SEC),
        .SET_SEC(SET_SEC), .WRONG_SEC(WRONG_SEC)
    ) u_fsm (
        .clk(clk), .rst(rst),
        .enter(enter_pulse), .set_req(set_pulse), .tick_1s(tick_1s),
        .pin_in(sw_s),
        .state(state), .tries(tries), .timer(timer),
        .unlocked(unlocked), .alarm(alarm)
    );

    // state numbers, same as door_lock_fsm.v
    localparam S_LOCKED = 3'd0, S_CHECK = 3'd1, S_UNLOCKED = 3'd2,
               S_WRONG  = 3'd3, S_LOCKOUT = 3'd4, S_SET_PIN = 3'd5;

    // ---------------- LEDs, buzzer, servo ----------------
    reg [25:0] free = 26'd0;
    always @(posedge clk) free <= free + 26'd1;
    wire blink = free[24];            // about 3 Hz at 100 MHz
    wire tone  = free[15];            // about 1.5 kHz at 100 MHz

    assign LED     = alarm ? {16{blink}} : sw_s;
    assign LED16_G = unlocked;
    assign LED16_R = ~unlocked;
    assign LED17_R = (state == S_WRONG) | (alarm & blink);
    assign LED17_G = 1'b0;
    assign BUZZER  = alarm & blink & tone;

    servo_pwm #(.CLK_HZ(CLK_HZ)) u_servo (
        .clk(clk), .rst(rst), .door_open(unlocked), .servo(SERVO));

    // ---------------- 7-segment messages ----------------
    // active-low {g,f,e,d,c,b,a}
    localparam [6:0] C_BLANK = 7'h7F, C_C = 7'h46, C_L = 7'h47, C_O = 7'h40,
                     C_S = 7'h12, C_P = 7'h0C, C_E = 7'h06, C_N = 7'h2B,
                     C_R = 7'h2F, C_T = 7'h07;

    function [6:0] hex7;
        input [3:0] v;
        case (v)
            4'h0: hex7 = 7'h40;  4'h1: hex7 = 7'h79;
            4'h2: hex7 = 7'h24;  4'h3: hex7 = 7'h30;
            4'h4: hex7 = 7'h19;  4'h5: hex7 = 7'h12;
            4'h6: hex7 = 7'h02;  4'h7: hex7 = 7'h78;
            4'h8: hex7 = 7'h00;  4'h9: hex7 = 7'h10;
            4'hA: hex7 = 7'h08;  4'hB: hex7 = 7'h03;
            4'hC: hex7 = 7'h46;  4'hD: hex7 = 7'h21;
            4'hE: hex7 = 7'h06;  4'hF: hex7 = 7'h0E;
        endcase
    endfunction

    wire [3:0] tens = timer / 10;
    wire [3:0] ones = timer % 10;

    reg [27:0] left, right;           // 4 digits x 7 bits each
    always @* begin
        right = {hex7(sw_s[15:12]), hex7(sw_s[11:8]), hex7(sw_s[7:4]), hex7(sw_s[3:0])};
        case (state)
            S_UNLOCKED: begin
                left  = {C_O, C_P, C_E, C_N};                  // OPEn
                right = {C_BLANK, C_BLANK, hex7(tens), hex7(ones)};
            end
            S_WRONG: begin
                left  = {C_E, C_R, C_R, C_BLANK};              // Err
                right = {C_BLANK, C_BLANK, C_BLANK, hex7({1'b0, tries})};
            end
            S_LOCKOUT: begin
                left  = {C_S, C_T, C_O, C_P};                  // StOP
                right = {C_BLANK, C_BLANK, hex7(tens), hex7(ones)};
            end
            S_SET_PIN: begin
                left  = {C_S, C_E, C_T, C_BLANK};              // SEt  (new PIN on the right)
            end
            default: begin
                left  = {C_C, C_L, C_O, C_S};                  // CLOS (closed)
            end
        endcase
    end

    wire [63:0] pat = {1'b1, left[27:21],  1'b1, left[20:14],
                       1'b1, left[13:7],   1'b1, left[6:0],
                       1'b1, right[27:21], 1'b1, right[20:14],
                       1'b1, right[13:7],  1'b1, right[6:0]};

    seg7_driver u_seg (.clk(clk), .rst(rst), .pat(pat), .seg(SEG), .dp(DP), .an(AN));
endmodule
