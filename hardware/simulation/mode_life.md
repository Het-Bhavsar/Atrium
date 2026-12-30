# Days per charge in each measurement mode

An estimate for the EVT pod, not a measurement: 30 mAh cell, 80 % of it used, 16 h awake in the chosen mode and 8 h in the sleep mode. The 1.8 V rail is an LDO, so what the rail draws, the cell gives. Oxygen-trend bursts and the gyroscope are not in these figures; [power_budget.md](power_budget.md) has them for smart.

| Mode, average current while in it | |
|---|---|
| Full | 357 µA |
| Smart | 169 µA |
| Lite | 80 µA |
| Sleep (every night) | 107 µA |

| Days on a new cell | Typical | Cautious |
|---|---|---|
| Full | 3.7 | 2.5 |
| Smart | 6.7 | 4.3 |
| Smart, taps on (#32) | 5.7 | 3.9 |
| Lite | 11.2 | 6.6 |
| Lite, taps on | 8.5 | 5.6 |
| Lite, with five 45-minute workouts a week in smart | 10.9 | 6.5 |

- **Cautious** triples the processor time, adds 40 % to the radio and takes the light module at its data-sheet maximum. The app shows figures near this column.
- **A week needs 143 µA on average.** Lite is the only mode near it on the cautious figures. It looks at the pulse for 30 s in every 2 minutes by day and measures in full at night.
- **Taps** add 42 µA while they are watched: the accelerometer runs at 240 Hz instead of 15 Hz (ST AN5845, table 10). They run only when switched on, worn, awake and in reach of the phone; the table assumes all 16 h.
- After a year or so (cell at 70 % usable) take off about an eighth.
- Measure each mode with a current meter on the first pods, then replace this page.
