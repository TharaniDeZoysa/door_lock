# FPGA-Based Digital Security Door Lock (Nexys A7)

## Files

```
door_lock/
├── src/
│   ├── door_lock_top.v    top level (pins, display messages, LEDs)
│   ├── door_lock_fsm.v    lock controller (states, PIN check, tries, timers, change PIN)
│   ├── debounce.v         button debouncer + press pulse
│   ├── tick_gen.v         1 second tick
│   ├── seg7_driver.v      8-digit 7-segment multiplexer
│   └── servo_pwm.v        optional servo (1 ms locked / 2 ms open)
├── sim/
│   ├── tb_door_lock_fsm.v self-checking testbench for the controller
│   └── tb_door_lock_top.v whole-system testbench
├── constraints/nexys_a7.xdc
└── scripts/build.tcl      optional one-click build
```

## How the lock works

| Item | Behaviour |
|---|---|
| PIN | 4 hex digits on SW[15:0] (SW15..SW12 = first digit). Default PIN **1234** = `0001 0010 0011 0100` |
| BTNC (centre) | ENTER: checks the PIN (or saves the new PIN in change mode) |
| BTNU (up) | CHANGE PIN: only while the door is unlocked |
| CPU RESET | Reset; the PIN goes back to 1234 |
| Correct PIN | LED16 green, display `OPEn` + seconds left, re-locks after 10 s |
| Wrong PIN | LED17 red, display `Err` + number of tries |
| 3 wrong PINs | Alarm: `StOP`, all LEDs flash, buzzer, locked out 30 s |
| Change PIN | Unlock, press BTNU (`SEt`), set new PIN on the switches, press BTNC |
| Display when locked | `CLOS` on the left, typed PIN on the right |

## Option A: GUI steps (Vivado already installed)

1. Open **Vivado** and click **Create Project** > Next.
2. Name it `door_lock`, choose a folder (path with no spaces), Next.
3. Project type: **RTL Project**, tick *Do not specify sources at this time*, Next.
4. Part: search **xc7a100tcsg324-1** and select it (use `xc7a50tcsg324-1` if your chip is the 50T). Finish.
5. **Add sources:** in *Flow Navigator* click **Add Sources** > *Add or create design sources* > Add Files, select all 6 files in `src/`.
6. **Add constraints:** Add Sources > *Add or create constraints* > select `constraints/nexys_a7.xdc`.
7. **Add simulation files:** Add Sources > *Add or create simulation sources* > select both files in `sim/`.
8. In *Sources*, right-click `door_lock_top` > **Set as Top** (it should be top for Design Sources).

### Simulate first

1. In *Sources > Simulation Sources*, right-click `tb_door_lock_fsm` > **Set as Top**.
2. Click **Run Simulation > Run Behavioral Simulation**.
3. Click **Run All** (or type `run all` in the Tcl console). The console prints `PASS:` lines and `ALL TESTS PASSED`.
4. Look at the waveform (`state`, `tries`, `unlocked`, `alarm`) and save screenshots for your report.
5. Repeat with `tb_door_lock_top` as the simulation top for the whole system.

### Build and program the board

1. Click **Run Synthesis**, then **Run Implementation**, then **Generate Bitstream** (or just Generate Bitstream, it runs the earlier steps).
2. Connect the Nexys A7 with the micro-USB cable and slide the power switch **ON**.
3. Click **Open Hardware Manager** > **Open Target** > **Auto Connect**.
4. Click **Program Device** > select `xc7a100t_0` > **Program**.
5. Test: SW = `0001 0010 0011 0100`, press the centre button. Green LED lights and the display shows `OPEn`.

## Option B: command line

```
cd door_lock
vivado -mode batch -source scripts/build.tcl
```

The bitstream is written to `vivado_proj/door_lock.runs/impl_1/door_lock_top.bit`. Program it from Hardware Manager as in step 3 above.

## Troubleshooting

- **Board not found in Hardware Manager:** check the cable and power switch, use a data USB cable, install cable drivers (Vivado folder `data/xicom/cable_drivers`, run `install_drivers`), then click *Refresh Device*.
- **"Unconstrained port" or pin errors:** compare `nexys_a7.xdc` with Digilent's `Nexys-A7-100T-Master.xdc` (download from the Digilent Nexys A7 resource page).
- **Display is dim or flickers:** this is normal at high camera shutter speeds; the scan runs at about 760 Hz.
- **Wrong part selected:** read the chip marking on your board (50T or 100T).
- **Servo/buzzer:** optional; connect to Pmod JA pin 1 (buzzer) and JA pin 2 (servo signal) with an external 5 V supply for the servo.

## Notes

The code was written and checked by reading, but it was not compiled or simulated in the environment where it was produced (no simulator available there). Run the two testbenches in Vivado first, and fix any message it reports.
