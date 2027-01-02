# Release checklist

Every Atrium release ties one hardware revision, one firmware revision and one app revision together, with the tests
run against that exact combination. A builder should be able to tell from this page which report applies to what they
hold. Fill in a new table for each release; never edit an old one.

## How to fill it in

1. **Hardware.** The board revision is the text on the bottom silkscreen (`ATRIUM EVT v0.1.0 2026-11` on the case,
   `EVT v0.1` on the flex). Record the Git commit of the released production files and the date of the DRC run.
2. **Firmware.** The pod's version comes from `firmware/src/VERSION`, and the build stamps the commit into the DIS
   Firmware Revision (`0.1.0+<commit>`). Bump a release in `VERSION` only: it sets both the MCUboot header the app
   checks before an update and the Firmware Revision the pod reports after it. `fw.sh build` stops if the two differ
   (`firmware/tests/check_version.py`), because a mismatch would show a good update as failed. Record which signing key
   signed the image: development key or the production key (never commit the key).
3. **App.** The version is `version:` in `app/android-ios/pubspec.yaml`, and the APK names on the release carry it.
   Install the release APKs themselves and open them before publishing: a debug build can work where the shrunk release
   build stops at start, as 0.1.2 did.
4. **Tests.** Record each result with its date, and whether it was run on a host, in simulation or on real hardware.
   "Simulated" and "measured" are never mixed in one cell.
5. **Open items.** Every open item in [open-items.md](open-items.md) that affects the release is listed by number.

## Files added since v0.3.0-evt

In the repository, not in a release yet. The boards in hand, the app and the case firmware are unchanged.

| | |
|---|---|
| Pod firmware 0.3.1 | Bluetooth announcements are started from one place, so they stay on when the pod powers up on 5 V, where 0.3.0 could go silent. For the 60 s in which a new phone can pair, the pod announces every 100 ms, so it is found at once. Tests, 2027-01-02: 202 of 202 unit tests, 26 of 26 simulator runs, and on the first pod: seen by a phone and a computer |
| Pod firmware 0.3.2 | The Bluetooth link runs at its fastest (15 to 30 ms) while an update arrives, also on the charger, where the normal interval is 2 s. Tests, 2027-01-02: 203 of 203 unit tests, 26 of 26 simulator runs. Loaded on the first pod over the wires, read back and running. The update speed is not measured yet |
| Rigid-flex pod board (`hardware/pod/rigid-flex/`) | Layout for the next build, for quotes. Checked on the files, 2027-01-01: EasyEDA DRC 0 errors, every net traced on the Gerber copper, parts and paste as on the built boards. Not made |
| Flex holder (`mechanical/flex-holder/`) | For connecting the flex on today's boards. Checked in CAD, 2027-01-01. Not printed |
| EasyEDA project | Exported again with the rigid-flex board in it |

## v0.3.0-evt (EVT, 1 January 2027)

A pod firmware release. The app and the charging-case firmware are the v0.2.0-evt files, byte for byte.

| | |
|---|---|
| Hardware | The EVT boards of v0.2.0-evt, unchanged and in hand. Changed in the files since: Flex v0.2: film open over the solder lands, ends marked RADIO and POWER (O-60). Not made yet. Programming jig: nest clearance 0.20 mm instead of 0.10. New: FDM versions of the pod shell and base, and a moving 3D model. Pod and case assemblies re-exported with flex v0.2 and the metallic silver finish; part shapes unchanged. Drawings redrawn with more dimensions. Flex reference body: 0.1 mm shorter, as the released flex |
| Firmware | Pod 0.3.0 (`atrium-pod-0.3.0.bin`, SHA-256 `3e71f4860f3749bfcde7572c6dc980c61126d9b111d695f7c5310fdf0fe3f575`; `atrium-pod-0.3.0-merged.hex`, SHA-256 `de9e3192123363fb46aed34661acd4e4544d460fc32c10ce5f8f2e7f2eae21be`), MCUboot **development** key, bench units only. New: the gyroscope as a raw stream, and research mode 12 with light, motion, gyroscope and bone vibration at once ([ble_gatt.md](ble_gatt.md) rev 19). Built from commit 4931572; the pod firmware source is the same at the tag. Case 0.1.2, unchanged |
| App | 0.2.0, unchanged. Its update check offers 0.3.0 to a pod on 0.2.0. New beside it: live signals (`app/live-signals/`), a page that streams the raw signals to a computer, records them and passes them to your own program |
| Built units | One pod on the bench, without cell or housing; case boards |

| Check | Where it ran | Result |
|---|---|---|
| The released flash file on a real pod | Bench, 5 V on VIN, no cell, 2027-01-02 | Written and verified. Runs for the minute watched with no restart or fault. Light, motion and charger chips answer; both temperature sensors read 33 °C |
| Pod firmware unit tests | Host, 2027-01-01 | 200 of 200 pass, and 5 of 5 for the vibration bench rig |
| Pod firmware in simulation | The released flash file on two nRF52832 models with models of the sensors and charger, 2027-01-01 | 14 scenes, 10 of them on both models: 24 of 24 runs as they must be |
| Every raw signal at once | Renode, bench build of the same source that steps through the modes by itself, 2027-01-01 | 10 s of mode 12: 38,295 vibration samples, none lost; light, motion and gyroscope complete. With the motion chip silent or the bus stuck for 1 s, one marked gap, then everything carries on. Bluetooth itself was not simulated |
| Radio island on its own | The released flash file on both models with no power island, 60 s, 2027-01-01 | Starts once, keeps running, light sensor reads. Shown in [getting started](getting-started-nordic.md#quick-start-the-radio-island-on-its-own) |
| Taps | Both models, bench build of the same source, 2027-01-01 | 4 of 4 as they must be |
| Update file | Host, 2027-01-01 | Version, checksum and signature read as the app and the bootloader read them; it holds the same code as the merged hex |
| Live signals page | Chrome engine, host, 2027-01-01 | 8 of 8 tests on packets from the firmware's own code; tried with a stand-in pod on new and old pod software |
| App with this firmware, Bluetooth, real sensor readings | Not run | Next, on the first pod (O-44, O-70) |

Open items that affect this release: those of v0.2.0-evt, and O-65 to O-70 in [open-items.md](open-items.md).

## The first boards (1 January 2027)

What has been built so far, from the v0.2.0-evt files, and what has been tried on it.

| | |
|---|---|
| Hardware built | Radio and power islands on the 1 × 2 panel, fabricated, assembled and X-rayed by JLCPCB; flex jumpers [v0.1](../legacy/flex-v0.1/) with the steel stiffener; charging-case boards, without their pogo pins. The differences from the files are listed in the [panel's README](../hardware/pod/islands-panel-1x2/README.md#as-built) |
| Not built | A complete pod, a complete charging case, the Plinth |
| Firmware to use | Pod 0.3.0 (`atrium-pod-0.3.0-merged.hex` from the release). Not 0.1.1. Case 0.1.2 (`atrium-case-0.1.2-evt.bin`) |

| Check | Where it ran | Result |
|---|---|---|
| X-ray of an assembled panel | JLCPCB's report, reviewed 2027-01-01 | Every ball present. Some gaps are hidden behind other parts and need a meter check |
| Flex against both islands | Host, on the fabricated Gerbers, 2027-01-01 | Every line joins the right pads; no opens, no shorts |
| Flex v0.2 files | EasyEDA DRC and a shape comparison of every Gerber layer with v0.1, 2027-01-01 | 0 errors. Only the bottom film and the printed text differ; all 20 lands are open |
| Flasher firmware (`firmware/flasher/`) | A real nRF52840 Dongle, 2027-01-01 | Runs; 1.813 V on a meter. OpenOCD connects to it |
| Flex connected by hand through its closed film | Bench, 2027-01-01 | Failed: the solder does not join. Next: open the film over the holes ([section 3](build-assembly-test.md#3-pod-flex-to-islands)) |
| First pod, boards assembled by JLCPCB, flex connected by hand | Bench, 2027-01-01 | Failed: no answer on SWD at 100, 400 or 1000 kHz. A photo shows the flex connected end for end. Nothing was erased or written |
| Pogo-pin charging | Not run | Needs a pod with a cell and a chosen pin ([pogo-charging.md](pogo-charging.md)) |
| Charging-case board | Not run | Meter check, flash and USB bring-up: [section 9](build-assembly-test.md#9-charging-case) |
| Flashing a complete pod (both islands and the flex) | Bench, 2027-01-02 | Firmware 0.3.0 written, verified and running |
| Radio of the same pod | Bench, 2027-01-02, firmware 0.3.1 | Seen by a phone and by a computer as "Atrium". As a receiver it heard nearby devices on all three advertising channels, the strongest at -49 dBm; its 32 MHz crystal is within 3 ppm |
| Light and motion on the same pod | Bench, 2027-01-02, a bench build of 0.3.1 that keeps the sensors on while 5 V is connected | Fingertip, 39 s: a clear pulse on green, infrared and red, 89 to 90 a minute on each. The pod's own estimate read 83 to 91. Light 25 and motion 15 samples a second, none lost; gravity reads 1 g. Not compared with a reference meter |
| Connecting and wireless update on the same pod | Bench, 2027-01-02, from a phone with nRF Connect Device Manager, to firmware 0.3.1 | Paired and updated. The upload of 181 KB took about 8 minutes, the swap and restart about 10 s. Read back over the wires: every byte of the image is right, and it is confirmed. The phone reconnected without pairing again, and the pod announces itself once the phone leaves. The app confirmed the image; the pod's own confirmation after 60 s has not been exercised on hardware. Not yet run with the Atrium app |
| Cell and charging | Not run | Next, on the same pod |

## v0.2.0-evt (EVT, 30 December 2026)

| | |
|---|---|
| Hardware | The boards as ordered for EVT, changed since v0.1.3-evt: (1) motion sensor LSM6DSV16BX in place of the LSM6DSOX, same land (17 November); (2) landing pads with 0 mask expansion, part spacing of at least 0.22 mm and clear polarity dots on both islands (23 November); (3) charging case re-placed and re-routed, 0.30 mm via holes; (4) flex on JLC's 0.11 mm stack with a steel stiffener and four pin holes; (5) pod 5.45 mm high for the measured cell, skin pad 0.10 mm; (6) new 1 × 2 islands panel for a small order; (7) schematics redrawn for reading, no circuit change (29 December). Production files and the EasyEDA project at the commit tagged v0.2.0-evt |
| Firmware | Pod 0.2.0 (`atrium-pod-0.2.0.bin`, SHA-256 `4eae0099a4c85502f0b60e63e51240cbdb8e9c9b200eb46a08749adc7af1893e`), MCUboot **development** key, bench units only: LSM6DSV16BX, 15 s watchdog, restart after a crash, silent sensors set up again, taps on the pod (#32, off by default). Case firmware 0.1.2 (`atrium-case-0.1.2-evt.bin`, SHA-256 `af91408dfb08942f9b1a8bf3da54fb67bc33662531d109614ae370db07915b14`): hardware watchdog, 6 MHz ADC clock, SWDIO pull-down. Both built from commit 0ac90a3; `firmware/` is the same at the tag. **Pod 0.1.1 does not support the motion sensor on these boards** |
| App | 0.2.0 (version codes 2004 arm64 and 1004 armeabi-v7a; same signing key as 0.1.2, so it installs over it). New look, day log, reminders, workouts, study clips, tap settings, agents (a demo; to host a connector yourself, build from source). **Fixes the Android app stopping at start: the published 0.1.2 APKs do not open** (the release build had stripped a constructor WorkManager's database needs) |
| Built units | None yet |

| Check | Where it ran | Result |
|---|---|---|
| App unit tests and analysis | Host, 2026-12-30 | Demo build 322 pass, 2 skipped, real-pod build 317 pass, 7 skipped, no analyzer issues |
| App release files on Android | Android 14 emulator, arm64, 2026-12-30 | The arm64 demo and pod APKs install over 0.1.2, open and show their pages with no errors; the demo also set a reminder. The 32-bit APKs were not run (the emulator has no 32-bit support) |
| App on iPhone | iOS Simulator, 2026-12-30 | Main pages in light and dark, and the agent connector end to end, on development builds. No iOS file is on the release |
| Agent connector | Host, 2026-12-30 | 13 of 13 tests. Not run on a public server or with a commercial agent |
| Pod firmware unit tests | Host (`native_sim`, Twister), 2026-12-30 | 199 of 199 pass |
| Pod firmware in simulation | The released flash file on two nRF52832 models with models of the sensors and charger, 2026-12-30 | 14 scenes, 10 of them on both models, all as they must be. Bluetooth connection, pairing, updates and taps were not simulated |
| Case firmware unit tests | Host, 2026-12-30 | 54 of 54 pass |
| Board DRC | EasyEDA, 2026-11-14 to 2026-11-23 | Islands, both panels and flex: 0 errors. Case: only J1's own pads to its own slots |
| Redrawn schematics | EasyEDA and host, 2026-12-29 | Netlists equal before and after, and equal to the boards' IPC-D-356A netlists on all 405 pins of 172 parts and pads |
| App with a real pod; firmware update end to end | Not run | Needs a built pod (O-44) |
| Anything on real hardware | Not run | No units yet |

Open items that affect this release: O-5, O-11 to O-21, O-25, O-28, O-32, O-34 to O-38, O-40, O-43 to O-47, O-51 and O-54 to O-64 in
[open-items.md](open-items.md), and the build items in [build-assembly-test.md](build-assembly-test.md#12-open-items).

## v0.1.3-evt (EVT, 11 November 2026)

| | |
|---|---|
| Hardware | The v0.1.2-evt boards with the pre-fabrication changes since. (1) 10 November (O-48): radio RF match in Nordic's order (C3 shunt first), ANT1 far pad unconnected, case R19 330k lid pull-up fitted, flex JP6 tied to the flex ground pour. (2) 10 November (O-49): power island C50 / C52 now 10 µF 0402, charging case D4 VBUS clamp, R3 / R4 2.2 k, R25 SWDIO_DIR pull-down; schematics redrawn in titled blocks. (3) 11 November (O-50): ANT1 on Kinghelm's land pattern (0.70 × 0.90 mm pads at 1.875 mm pitch), a straight feed into pad 2 and the antenna keep-out reshaped to keep ground at x 18.76 mm; all 20 panel copies. Silkscreen text unchanged. Production files and the EasyEDA project at the commit tagged v0.1.3-evt |
| Firmware | Unchanged: pod 0.1.1 (MCUboot **development** key, bench units only) and case firmware 0.1.1. The same image files are attached to the v0.1.3-evt release, byte for byte (pod SHA-256 `864a3418…f7dd`), so the app's update check finds the pod image on the latest release |
| App | Unchanged at 0.1.2; the same APKs are attached to the v0.1.3-evt release |
| Built units | None yet |

| Check | Where it ran | Result |
|---|---|---|
| Board DRC | EasyEDA, 2026-11-10 and 2026-11-11 | Radio island and panel: 0 errors after the antenna change, proven live with a planted short on each. Power island: 0 (2026-11-10). Flex: re-run 2026-11-10 after the JP6 tie. Case: only J1's own pads to its own slots (0.171 mm against 0.2 mm), inside the vendor footprint |
| Gerber check | Host, on the exported Gerbers, 2026-11-11 | Radio island: no shorts or opens against the IPC-D-356A netlist; drills and every layer but top copper, top mask, top paste and top silk identical to v0.1.2-evt, and those change only at the antenna; JLC HDI rules met except the two O-47 vias. Panel: drills identical hole for hole, inner and bottom layers identical, top-layer changes equal to 20 × the radio change. BOM and CPL unchanged apart from ANT1's pad-1 position in the radio CPL |
| Mechanical fit | CAD, 2026-11-11, on the 10 November boards | Pod: no part clashes with the housing, cell, stiffener, flex or the other board; same open items as before (O-38 crush, courtyard near-misses). Case: no clashes; D4 and R25 clear; TH2 still 0.100 mm from the deck (O-46). The antenna change moves pads only. The copper-layer checks (optical-module pads, pogo pads) need the copper STEP exports and were not re-run |
| Datasheet review | 2026-11-11 | O-1 to O-4, O-6, O-7, O-22 to O-24, O-26, O-29 to O-31, O-33 closed with sources; O-50 opened and closed |
| Firmware and app tests | Not re-run | Unchanged |

Open items that affect this release: O-5, O-9 to O-21, O-25, O-28, O-32, O-34 to O-38, O-40, O-43 to O-47 in [open-items.md](open-items.md), and the build items in
[build-assembly-test.md](build-assembly-test.md#12-open-items).

## v0.1.2-evt (EVT, 10 November 2026)

| | |
|---|---|
| Hardware | The same boards as v0.1.1-evt (silkscreen unchanged), with the 2026-11-10 blind-via change on both islands and the panel: 12 of the 14 blind vias closer than JLC's 0.35 mm to the routed edge were moved (O-47), and the panel BOM now lists the released nRF52832-CIAA-G-R7, MAXM86161AEFD+T and LQM18DN100M70L. Flex and case unchanged. Production files and the EasyEDA project at the commit tagged v0.1.2-evt |
| Firmware | Unchanged from v0.1.1-evt: pod 0.1.1 (MCUboot **development** key, bench units only) and case firmware 0.1.1. The same image files are attached to the v0.1.2-evt release, byte for byte (pod SHA-256 `864a3418…f7dd`), so the app's update check finds the pod image on the latest release |
| App | 0.1.2 (version codes 2003 arm64 and 1003 armeabi-v7a; APKs on the v0.1.2-evt release, signed with the same key as 0.1.1, so they install over it). Raw signal recording (Settings, Research; off by default), raw light and motion export, and the real size under "On this phone" |
| Built units | None yet |

| Check | Where it ran | Result |
|---|---|---|
| Board DRC | EasyEDA, 2026-11-10, after the via change | Radio and power islands, panel: 0 errors. Flex and case: not re-run (unchanged) |
| Gerber check | Host, on the released Gerbers, 2026-11-10 | No shorts or opens against the IPC-D-356A netlists; copper and hole spacing at or above JLC's minimums; JLC HDI rules met except two radio vias at 0.289 and 0.291 mm from the edge (O-47); the 20 panel copies match the islands |
| Mechanical fit | Not re-run | Vias and tracks only; no outline or part moved |
| Pod and case firmware unit tests | Not re-run | Firmware unchanged: 177 of 177 and 48 of 48 at v0.1.1-evt |
| App unit tests and analysis | Host (`flutter test`, `flutter analyze`) | 179 of 179 pass, no analyzer issues |
| App on a device | iOS Simulator, demo build | Raw recording, the session list, export (light CSV, motion CSV, raw file) and delete work. Not run on an Android device or with a real pod |
| Raw stream from a real pod | Not run | Check on the bench, including the sleep window, where the 4 s connection interval may drop notifications (the session's missed count shows it) |
| Firmware update end to end | Not run | Needs a built pod (O-44) |
| Battery life, radio range, sensor accuracy | Simulation only / not run | As for v0.1.0-evt. The raw stream's battery cost (about 8 % by day, 14 % at night) is an estimate |

Open items that affect this release: O-36 to O-47 in [open-items.md](open-items.md), and the build items in
[build-assembly-test.md](build-assembly-test.md#12-open-items).

## v0.1.1-evt (EVT, 10 November 2026)

| | |
|---|---|
| Hardware | The same boards as v0.1.0-evt (silkscreen unchanged), with the 2026-11-10 part-spacing change on both islands (O-45) and the islands panel at 4 × 5, 83 × 71 mm. Production files and the EasyEDA project at the commit tagged v0.1.1-evt |
| Firmware | Pod 0.1.1 (`atrium-pod-0.1.1.bin`, SHA-256 `864a3418…f7dd`), signed with MCUboot's **development** key (bench units only). Case firmware at the tag: the fast over-current check now arms 10 ms after every VIN switch-on, the feed start and the signature and soft-reset pulses included |
| App | 0.1.1 (version codes 2002 arm64 and 1002 armeabi-v7a; APKs on the v0.1.1-evt release, same signing key as 0.1.0, so they install over it). OTA reports done only once the pod confirms the image; heart-rate gaps stay gaps; walks split on gaps over 2 min; Export data writes real CSVs |
| Built units | None yet |

| Check | Where it ran | Result |
|---|---|---|
| Board DRC | EasyEDA, 2026-11-10 | Radio and power islands, panel: 0 errors. Flex and case: known, accepted items only |
| Mechanical fit | CAD, 2026-11-10, on the released boards | No failures. Open items as in `mechanical/reports/`; new: TH2 courtyard at the 0.100 mm minimum to the deck (O-46) |
| Pod firmware unit tests | Host (`native_sim`, Twister) | 177 of 177 pass; `check_version.py` self-test 7 of 7 |
| Case firmware unit tests | Host (`make -C firmware/case test`) | 48 of 48 pass. In the host timing model a short is cut 30–50 ms after VIN comes on (it was 210–720 ms) |
| App unit tests and analysis | Host (`flutter test`, `flutter analyze`) | 163 of 163 pass, no analyzer issues |
| App on a device | iOS Simulator | Demo export shares a 183-line daily CSV; an empty store disables Export. Not run on an Android device or with real pod records |
| Firmware update end to end | Not run | Needs a built pod (O-44) |
| Short-circuit cut-off on a real dock | Not run | Oscilloscope on the first case; check the SY6280 turn-on against the 10 ms blanking (build item B-8) |
| Case charger temperature cut-off | Not run | TH2 against a thermocouple on the cell (O-46, B-10) |
| Battery life, radio range, sensor accuracy | Simulation only / not run | As for v0.1.0-evt |

Open items that affect this release: O-36 to O-46 in [open-items.md](open-items.md), and the build items in
[build-assembly-test.md](build-assembly-test.md#12-open-items).

## v0.1.0-evt (EVT, November 2026)

| | |
|---|---|
| Hardware | Islands panel, flex jumper and charging case as released in `hardware/`. EasyEDA project `hardware/easyeda/Atrium_EVT.epro2`. Since the tag: case charger BQ24040 with a cell-temperature cut-off (R5 2.7 k, R24, TH2), optical module MAXM86161AEFD+T, nRF52832-CIAA-G-R7 ordering code, LQM18DN100M70L inductor, 1N5819WS diodes, TPS61023DRLR, CL21A226MAYNNNE (see `docs/open-items.md` O-41) |
| Firmware | Pod 0.1.0, signed with MCUboot's **development** key (bench units only). Case firmware as in `firmware/case/` |
| App | 0.1.0 (APKs on the v0.1.0-evt release) |
| Built units | None yet |

| Check | Where it ran | Result |
|---|---|---|
| Board DRC | EasyEDA | Radio and power islands, panel: 0 errors. Flex and case: known, accepted items only (`hardware/README.md`). Case re-checked 2026-11-10 after the charger change: two USB-C footprint slot notes, nothing else |
| Pod firmware unit tests | Host (`native_sim`, Twister) | 177 of 177 pass |
| Case firmware unit tests | Host (`make -C firmware/case test`) | 45 of 45 pass, including the 50 ms short-circuit cut-off |
| Case charger temperature cut-off | Not run | Hot air and freeze spray on TH2, thermocouple on U2 (build item B-10) |
| App unit tests | Host (`flutter test`) | Pass; see the app README for the count |
| Firmware on hardware | Not run | No units built |
| Battery life | Simulation only | About 4 days (3.6–8 days simulated range); to be measured |
| Short-circuit cut-off on a real dock | Not run | Measure with an oscilloscope on the first case (build item B-8) |
| Radio range on the head | Simulation only | Link budget in `hardware/simulation/`; to be measured |
| Sensor accuracy | Not run | Heart rate, HRV, temperature and sleep need pod recordings against references |

Open items that affect this release: O-36 to O-42 in [open-items.md](open-items.md), and the build items in
[build-assembly-test.md](build-assembly-test.md#12-open-items).
