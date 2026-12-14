`timescale 1ns / 1ps
// Whole-system testbench: pushes buttons, flips switches, watches the LEDs.
// Parameters are shrunk so one "second" is 10,000 clocks and debouncing is 5 clocks.
module tb_door_lock_top;
    reg         clk = 0;
    reg         resetn = 0;
    reg  [15:0] sw = 16'h0000;
    reg         btnc = 0, btnu = 0;
    wire [15:0] led;
    wire        led16_r, led16_g, led17_r, led17_g;
    wire [6:0]  seg;
    wire        dp, buzzer, servo;
    wire [7:0]  an;

    door_lock_top #(.CLK_HZ(10_000), .DEBOUNCE_CYCLES(5),
                    .RELOCK_SEC(3), .LOCKOUT_SEC(4), .SET_SEC(5), .WRONG_SEC(2)) dut (
        .CLK100MHZ(clk), .CPU_RESETN(resetn), .SW(sw), .BTNC(btnc), .BTNU(btnu),
        .LED(led), .LED16_R(led16_r), .LED16_G(led16_g),
        .LED17_R(led17_r), .LED17_G(led17_g),
        .SEG(seg), .DP(dp), .AN(an), .BUZZER(buzzer), .SERVO(servo));

    always #5 clk = ~clk;

    integer errors = 0;

    task check(input [255:0] name, input condition);
        begin
            if (condition) $display("PASS: %0s", name);
            else begin $display("FAIL: %0s", name); errors = errors + 1; end
        end
    endtask

    task push(input integer which);        // 0 = BTNC (enter), 1 = BTNU (set)
        begin
            if (which == 0) btnc = 1; else btnu = 1;
            repeat (40) @(posedge clk);
            btnc = 0; btnu = 0;
            repeat (40) @(posedge clk);
        end
    endtask

    task wait_seconds(input integer n);
        begin repeat (n * 10_000 + 100) @(posedge clk); end
    endtask

    initial begin
        $dumpfile("tb_door_lock_top.vcd");
        $dumpvars(0, tb_door_lock_top);

        repeat (10) @(posedge clk);
        resetn = 1;
        repeat (10) @(posedge clk);
        check("locked after reset: red on, green off", led16_r && !led16_g);

        sw = 16'h1234;  repeat (10) @(posedge clk);
        push(0);
        check("correct PIN: green LED on", led16_g && !led16_r);
        check("servo output is toggling or high/low legal", servo === 1'b0 || servo === 1'b1);
        wait_seconds(4);
        check("auto re-lock: red LED on", led16_r && !led16_g);

        sw = 16'h0000;  repeat (10) @(posedge clk);
        push(0);
        check("wrong PIN: LED17 red on", led17_r);
        wait_seconds(3);
        push(0);
        wait_seconds(3);
        push(0);
        // lockout: door stays locked even with the right PIN
        sw = 16'h1234;  repeat (10) @(posedge clk);
        push(0);
        check("lockout: door stays locked", led16_r && !led16_g);
        wait_seconds(5);
        push(0);
        check("after lockout the correct PIN opens", led16_g);

        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d TEST(S) FAILED", errors);
        $finish;
    end
endmodule
