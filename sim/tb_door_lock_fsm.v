`timescale 1ns / 1ps
// Self-checking testbench for the controller.  Prints PASS/FAIL lines and a summary.
module tb_door_lock_fsm;
    reg         clk = 0, rst = 1;
    reg         enter = 0, set_req = 0, tick_1s = 0;
    reg  [15:0] pin_in = 16'h0000;
    wire [2:0]  state, tries;
    wire [5:0]  timer;
    wire        unlocked, alarm;

    localparam LOCKED = 0, CHECK = 1, UNLOCKED = 2, WRONG = 3, LOCKOUT = 4, SET_PIN = 5;

    // short times so the simulation is quick
    door_lock_fsm #(.RELOCK_SEC(3), .LOCKOUT_SEC(4), .SET_SEC(5), .WRONG_SEC(2),
                    .MAX_TRIES(3), .DEFAULT_PIN(16'h1234)) dut (
        .clk(clk), .rst(rst), .enter(enter), .set_req(set_req), .tick_1s(tick_1s),
        .pin_in(pin_in), .state(state), .tries(tries), .timer(timer),
        .unlocked(unlocked), .alarm(alarm));

    always #5 clk = ~clk;               // 100 MHz

    integer errors = 0;

    task check(input [255:0] name, input condition);
        begin
            if (condition) $display("PASS: %0s", name);
            else begin
                $display("FAIL: %0s  (state=%0d tries=%0d timer=%0d)", name, state, tries, timer);
                errors = errors + 1;
            end
        end
    endtask

    task press_enter;
        begin
            @(negedge clk); enter = 1;
            @(negedge clk); enter = 0;
            repeat (3) @(negedge clk);
        end
    endtask

    task press_set;
        begin
            @(negedge clk); set_req = 1;
            @(negedge clk); set_req = 0;
            repeat (3) @(negedge clk);
        end
    endtask

    task tick(input integer n);
        integer i;
        begin
            for (i = 0; i < n; i = i + 1) begin
                @(negedge clk); tick_1s = 1;
                @(negedge clk); tick_1s = 0;
                repeat (2) @(negedge clk);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_door_lock_fsm.vcd");
        $dumpvars(0, tb_door_lock_fsm);

        repeat (4) @(negedge clk);
        rst = 0;
        repeat (2) @(negedge clk);
        check("after reset: LOCKED", state == LOCKED && !unlocked && !alarm);

        // 1. correct PIN opens, then auto re-locks
        pin_in = 16'h1234;
        press_enter;
        check("correct PIN -> UNLOCKED", state == UNLOCKED && unlocked);
        tick(3);
        check("auto re-lock after RELOCK_SEC", state == LOCKED && !unlocked);

        // 2. wrong PIN x3 -> lockout
        pin_in = 16'h0000;
        press_enter;
        check("wrong PIN #1 -> WRONG, tries=1", state == WRONG && tries == 1 && !unlocked);
        tick(2);
        check("WRONG returns to LOCKED", state == LOCKED);
        press_enter;
        check("wrong PIN #2 -> WRONG, tries=2", state == WRONG && tries == 2);
        tick(2);
        press_enter;
        check("wrong PIN #3 -> LOCKOUT, alarm on", state == LOCKOUT && alarm && tries == 3);

        // correct PIN is ignored during lockout
        pin_in = 16'h1234;
        press_enter;
        check("ENTER ignored during LOCKOUT", state == LOCKOUT && !unlocked);
        tick(4);
        check("LOCKOUT ends -> LOCKED, tries cleared", state == LOCKED && !alarm && tries == 0);

        // 3. change PIN
        press_enter;
        check("unlock again", state == UNLOCKED);
        press_set;
        check("BTN set -> SET_PIN", state == SET_PIN && unlocked);
        pin_in = 16'hBEEF;
        press_enter;
        check("new PIN saved -> UNLOCKED", state == UNLOCKED);
        tick(3);
        check("re-lock", state == LOCKED);

        pin_in = 16'h1234;
        press_enter;
        check("old PIN rejected", state == WRONG && !unlocked);
        tick(2);
        pin_in = 16'hBEEF;
        press_enter;
        check("new PIN accepted", state == UNLOCKED && unlocked);

        // 4. set request is ignored while locked
        tick(3);
        press_set;
        check("set request ignored while LOCKED", state == LOCKED);

        // 5. reset restores default PIN
        rst = 1; repeat (2) @(negedge clk); rst = 0; repeat (2) @(negedge clk);
        pin_in = 16'h1234;
        press_enter;
        check("after reset default PIN works", state == UNLOCKED);

        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d TEST(S) FAILED", errors);
        $finish;
    end
endmodule
