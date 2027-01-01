# Quick start

Five ways into Atrium, from "look at it on my phone" to "build a pod". Pick the one you need; each stands on its own.

| I want to | Go to | Needs |
|---|---|---|
| See the app | [1. Try the app](#1-try-the-app-no-hardware) | An Android phone |
| Read the design | [2. Open the files](#2-open-the-files) | A PDF viewer; optionally KiCad or Altium |
| Build the firmware | [3. Build the firmware](#3-build-the-firmware) | Docker |
| Make pods and cases | [4. Order and assemble](#4-order-and-assemble) | A PCBA account, a 3D printer |
| Flash and pair a pod | [5. Flash and pair](#5-flash-and-pair) | A Nordic nRF52840 Dongle and a 5 V bench supply |

## 1. Try the app (no hardware)

1. On an Android phone, open the [latest release](https://github.com/Het-Bhavsar/Atrium/releases/latest).
2. Download `atrium-0.2.0-demo-arm64-v8a.apk` (use `armeabi-v7a` on an older 32-bit phone).
3. Open it and allow the install from your browser when Android asks.
4. Start the app. The demo build runs on sample data, so every screen works without a pod.

The `pod` APKs are the same app talking to a real pod over Bluetooth. On iOS, build from source (step 3, App).

## 2. Open the files

```bash
git clone https://github.com/Het-Bhavsar/Atrium.git
```

- **No tools:** every board has a schematic PDF and a PCB PDF next to its sources (`hardware/*/*/schematic/`, `pcb/`); every
  part has a drawing PDF in `mechanical/*/drawings/`.
- **EDA:** the `.SchDoc` (one per schematic page) and `.PcbDoc` files open in Altium Designer, and in KiCad through File → Import.
- **CAD:** STEP files open in any CAD tool (FreeCAD, Fusion, Onshape); GLB files open in a browser 3D viewer.
- **Where to start reading:** [architecture](architecture.md), then [mechanical](mechanical.md) and
  [charging case](charging-case.md).

## 3. Build the firmware

Only Docker is needed on a Mac or Linux host; the toolchains live in images.

**Pod (nRF52832, Zephyr):**

```bash
firmware/tests/fw.sh image
```

```bash
firmware/tests/fw.sh test
```

```bash
firmware/tests/fw.sh build
```

The first builds the image once (about 10 minutes). `test` runs the unit tests; `build` writes
`firmware/build/atrium_pod_merged.hex` for SWD and `firmware/build/src/zephyr/zephyr.signed.bin` for updates over
Bluetooth. For production, sign with your own key: see [flashing and test](flashing-and-test.md#programming-the-nrf52832).

**Case (CH32V003):**

```bash
firmware/case/tools/case.sh image
```

```bash
firmware/case/tools/case.sh build
```

This writes `firmware/case/build/atrium_case.bin`.

**App (Flutter 3.47, Android and iOS)**, from `app/android-ios`:

```bash
flutter pub get
```

```bash
flutter test
```

```bash
flutter run
```

Add `--dart-define=ATRIUM_REAL_DATA=true` to `flutter run` to use a real pod instead of the demo data.

## 4. Order and assemble

1. **Pod boards:** for a few pods, order `hardware/pod/islands-panel-1x2/` (2 pods per panel), the panel the first boards
   were made on. For 20 at a time, order `hardware/pod/islands-panel/`. Both are 6-layer HDI, 0.82 mm, as a two-sided
   PCBA. Read the [order notes](../hardware/pod/islands-panel-1x2/README.md#order-notes) first.
2. **Flex:** order `hardware/pod/flex-jumper/production/` as a 2-layer polyimide flex, 0.11 mm, ENIG, with a 0.10 mm
   stainless steel stiffener (remark: SUS430, magnetic) as drawn on the Document layer. It has no parts. This is flex v0.2:
   follow its [order note](../hardware/README.md#ordering).
3. **Case board:** order `hardware/case/charging-case/production/` as a one-sided PCBA with a 0.10 mm stencil. It arrives
   **without its four pogo pins**: they are not in the BOM, and the part is still to be chosen
   ([open item O-40](open-items.md)).
4. **Parts not on the boards:** the 30 mAh cell, the case cell, magnets, spring pins and the skin pads are listed in
   [build, assembly and test](build-assembly-test.md).
5. **Enclosures:** print the STL files in `mechanical/pod/`, `mechanical/case/`, `mechanical/plinth/` (optional) and
   `mechanical/programming-jig/` for EVT fit checks; the drawings give the tolerances. On a filament printer use the `_fdm`
   shell and base: [which file to print](../mechanical/README.md#which-file-to-print).
6. **Assemble** in the order of [build, assembly and test](build-assembly-test.md): join the islands with the flex, bring
   and flash the pod on the bench before the cell, fit the cell, close the shell, then run the end-of-line test. Cut the
   panel tabs, never snap them.

## 5. Flash and pair

**Pod.** Follow [getting started with the Nordic nRF52840 Dongle](getting-started-nordic.md). It goes from bare boards to a
running pod: checks, flex, wiring, first power and flashing. The pod works at 1.8 V, so never wire a fixed 3.3 V probe to
it. With a J-Link or an nRF52 DK, see [flashing and test](flashing-and-test.md#programming-the-nrf52832).

**Case.** Before the cell is fitted, connect a WCH-LinkE to TP1 (SWIO), TP2 (3.3 V) and TP3 (GND) on the case board:

```bash
minichlink -w firmware/case/build/atrium_case.bin flash -b
```

Then write the option byte once per board, as in [`firmware/case/README.md`](../firmware/case/README.md): it starts the
hardware watchdog. **Don't run `minichlink -D`** on a case board; it turns that watchdog off again.

**Charge.** The first pods charge on two pogo pins in the programming jig: [pogo charging](pogo-charging.md).

**Pair.** Install the `pod` APK (or run the app with real data). Start the pod, or lift it out of the case, and
pair from the app within 60 seconds: the pod only accepts new phones just after it boots and just after a lift.

Details, limits and the production test are in [flashing and test](flashing-and-test.md).

## Stuck?

Open an issue with the matching template (bug, hardware issue, test report), or read
[CONTRIBUTING.md](../CONTRIBUTING.md) to send a fix.
