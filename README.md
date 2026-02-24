# 60hz
```
> TEST_DURATION=900 ./measure-hz-battery.sh 60

╔══════════════════════════════════════════╗
║   Hz Battery Benchmark — 60Hz Test      ║
╚══════════════════════════════════════════╝

[OK]    Hyprland is running
[OK]    Battery sysfs files accessible
[OK]    Battery status: Discharging
[INFO]  Current battery level: 90%

[INFO]  Switching eDP-2 to 2880x1800@60Hz...
[OK]    Display confirmed at 60.00100Hz

[INFO]  Starting 60Hz test
[INFO]  Duration: 15 minutes (180 samples @ 5s intervals)
[INFO]  Log file: /home/said/Developer/scripts/hz-test-60hz-20260224-151629.csv

  Elapsed     Power (W)    Sample
  ─────────   ─────────    ──────
   0:00 / 15:00     9.6601 W    1/180
   0:56 / 15:00    10.8314 W    12/180
   1:56 / 15:00    10.6500 W    24/180
   2:56 / 15:00    10.7484 W    36/180
   3:56 / 15:00    10.7580 W    48/180
   4:56 / 15:00    10.6797 W    60/180
   5:56 / 15:00    10.7656 W    72/180
   6:56 / 15:00    10.7412 W    84/180
   7:57 / 15:00    10.6714 W    96/180
   8:57 / 15:00    10.6643 W    108/180
   9:57 / 15:00    10.7122 W    120/180
  10:57 / 15:00    10.6010 W    132/180
  11:57 / 15:00    10.7877 W    144/180
  12:57 / 15:00    10.7555 W    156/180
  13:58 / 15:00    10.6725 W    168/180
  14:58 / 15:00    10.6590 W    180/180

[OK]    Data collection complete!

=== 60Hz Test Summary ===
  Duration:    15.0 min (180 samples)
  Avg Power:   10.70 W
  Min Power:   9.66 W
  Max Power:   11.05 W
  Energy Used: 2.671 Wh

[INFO]  Log file: /home/said/Developer/scripts/hz-test-60hz-20260224-151629.csv
```

# 120hz
```
> TEST_DURATION=900 ./measure-hz-battery.sh 120

╔══════════════════════════════════════════╗
║   Hz Battery Benchmark — 120Hz Test      ║
╚══════════════════════════════════════════╝

[OK]    Hyprland is running
[OK]    Battery sysfs files accessible
[OK]    Battery status: Discharging
[INFO]  Current battery level: 82%

[INFO]  Switching eDP-2 to 2880x1800@120Hz...
[OK]    Display confirmed at 120.00000Hz

[INFO]  Starting 120Hz test
[INFO]  Duration: 15 minutes (180 samples @ 5s intervals)
[INFO]  Log file: /home/said/Developer/scripts/hz-test-120hz-20260224-154825.csv

  Elapsed     Power (W)    Sample
  ─────────   ─────────    ──────
   0:00 / 15:00     9.9268 W    1/180
   0:55 / 15:00    12.1243 W    12/180
   1:55 / 15:00    12.3030 W    24/180
   2:55 / 15:00    12.2222 W    36/180
   3:55 / 15:00    12.3368 W    48/180
   4:55 / 15:00    12.2463 W    60/180
   5:55 / 15:00    12.1730 W    72/180
   6:56 / 15:00    12.3141 W    84/180
   7:56 / 15:00    12.2068 W    96/180
   8:56 / 15:00    12.4823 W    108/180
   9:56 / 15:00    12.2907 W    120/180
  10:56 / 15:00    12.4192 W    132/180
  11:56 / 15:00    12.5172 W    144/180
  12:56 / 15:00    12.4862 W    156/180
  13:56 / 15:00    12.4340 W    168/180
  14:57 / 15:00    12.3246 W    180/180

[OK]    Data collection complete!

=== 120Hz Test Summary ===
  Duration:    14.9 min (180 samples)
  Avg Power:   12.29 W
  Min Power:   9.93 W
  Max Power:   12.69 W
  Energy Used: 3.065 Wh

[INFO]  Log file: /home/said/Developer/scripts/hz-test-120hz-20260224-154825.csv
```

# Comparison:
```
> ./measure-hz-battery.sh compare

╔══════════════════════════════════════════╗
║   Hz Battery Benchmark — Comparison      ║
╚══════════════════════════════════════════╝

[INFO]  Comparing logs:
[INFO]    60Hz:  hz-test-60hz-20260224-151629.csv
[INFO]    120Hz: hz-test-120hz-20260224-154825.csv

=== 60Hz Test Summary ===
  Duration:    15.0 min (180 samples)
  Avg Power:   10.70 W
  Min Power:   9.66 W
  Max Power:   11.05 W
  Energy Used: 2.671 Wh

=== 120Hz Test Summary ===
  Duration:    14.9 min (180 samples)
  Avg Power:   12.29 W
  Min Power:   9.93 W
  Max Power:   12.69 W
  Energy Used: 3.065 Wh

=== Comparison ===
  60Hz avg:    10.70 W
  120Hz avg:   12.29 W
  Delta:       +1.58 W (14.8%)

  Projected battery life (68.9 Wh battery):
    @ 60Hz:    ~6.4 hours
    @ 120Hz:   ~5.6 hours
    Savings:   ~0.8 hours (50 min) at 60Hz
```
