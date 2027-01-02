# Getting started: flash a pod with the Nordic nRF52840 Dongle

From a bare islands panel to a pod that runs firmware, using Nordic's USB dongle as the programmer. Read it once to the
end before you start.

**Status, January 2027 (EVT).** The flasher runs on a real dongle and reads 1.813 V on a meter. On 2 January 2027 it
programmed the first pod. It runs, and a phone and a computer see it as "Atrium". It has also taken its first wireless update from a phone.

![Wiring: the five flex contacts, the bench supply and the dongle](images/flashing/nordic_dongle_setup.png)

## Why a special flasher

The pod's chip works at **1.8 V**. Most low-cost probes drive 3.3 V, which can damage it. The dongle's chip can run its
own pins at 1.8 V, so it connects straight to the pod with no level shifter. Its firmware measures that voltage and
keeps its pins disconnected if it is wrong.

A SEGGER J-Link or an nRF52 DK also works, because both follow the target's voltage: see
[flashing and test](flashing-and-test.md#programming-the-nrf52832). Never wire a fixed 3.3 V probe to a pod, a WCH-LinkE
included. The WCH-LinkE is for the charging case only.

## What you need

| Item | Notes |
|---|---|
| nRF52840 Dongle | Nordic PCA10059, bare board with a USB plug |
| Bench supply | 5.0 V with an adjustable **50 mA** current limit |
| Multimeter | Resistance and DC volts |
| Two islands and one flex | Radio and power island from the islands panel, and the flex jumper |
| Soldering iron | Flat or chisel tip about 1 mm wide, 320–340 °C; flux; a microscope or a strong loupe |
| Thin wire | Under 10 cm to the dongle |
| Computer | Written for and tested on a Mac. The same tools exist for Linux, but the steps are untested there |

On a Mac, install [nRF Util](https://docs.nordicsemi.com/bundle/nrfutil/page/README.html) from Nordic, then its dongle
loader and OpenOCD:

```bash
nrfutil install nrf5sdk-tools
```

```bash
brew install open-ocd
```

Get this repository, and download `atrium-pod-0.3.0-merged.hex` from the
[v0.3.0-evt release](https://github.com/Het-Bhavsar/Atrium/releases/tag/v0.3.0-evt) into `firmware/flasher/`. **Don't use
pod firmware 0.1.1:** it does not support the motion sensor on these boards.

## 1. Turn the dongle into the flasher

Do this once. **No pod may be connected.**

1. Plug the dongle into USB and press its small RESET button, the one on the side. The red LED pulses: it is ready to load.
2. Find its port:

   ```bash
   ls /dev/cu.usbmodem*
   ```

3. From `firmware/flasher/`, load the firmware, with your port in place of `PORT`:

   ```bash
   nrfutil nrf5sdk-tools dfu usb-serial -pkg prebuilt/atrium-flasher-nordic-dongle.zip -p PORT -b 115200
   ```

   It ends with "Device programmed". The green LED then blinks slowly. Fast blinking means the voltage is wrong: stop.
4. Ask the flasher for its own voltage:

   ```bash
   ./flash.sh status
   ```

5. **Measure it with a meter. This is the reading that counts.** With the dongle plugged in, VDD OUT to GND must read
   **1.71 to 1.89 V**. Pads 0.17 and 0.20 must never read above 1.89 V.

With the chip facing you and the USB plug at the top, the pads are:

| Left edge, from the USB end | | Right edge, from the USB end | |
|---|---|---|---|
| 1 | 0.13 | 1 | VBUS: 5 V, never connect it to a pod |
| 2 | 0.15 | 2 | **VDD OUT** |
| **3** | **0.17 = SWDIO** | 3 | **GND** |
| **4** | **0.20 = SWDCLK** | 4 | 0.31 |

The dongle keeps the 1.8 V setting even if you load other firmware on it later.

## 2. Check the islands before any power

Keep the panel whole. Meter on resistance, black lead on GND. Let each reading settle: the capacitors charge from the
meter.

| Measure to GND | Where | Good |
|---|---|---|
| VSYS, radio island | C30 | above 1 kΩ |
| 1.8 V, radio island | C8 | above 1 kΩ |
| VIN | C50 | above 1 kΩ |
| VSYS, power island | C51 | above 1 kΩ |
| 1.8 V for the motion sensor | C60 | above 1 kΩ |
| CELL+ | BT1 | not a short |
| SWDIO, SWDCLK | JR9, JR10 | not a short, and not joined to each other |

There are no dedicated pads for these nets, so touch one end of the named capacitor; the other end is GND. BT2 is **not**
GND: the cell-protection chip sits between them. Positions are in the [probe-point table](flashing-and-test.md#probe-points).

Then **cut** the tabs with a blade or a fine saw, never snap them, and repeat the table.

**If a reading is out of range, stop with that pod.**

## Quick start: the radio island on its own

You can load the software and see Atrium on your phone before you join anything. The radio island has the processor, its own
1.8 V supply, the antenna and the optical sensor, so four thin wires are enough. Keep this island for the bench.

![Four wires on the radio island: SWDCLK, SWDIO, VSYS and GND](images/flashing/flash_one_board.png)

1. Do parts 1 and 2 above, then solder the four wires to the flex pads with the optical sensor facing you: GND (JR1),
   VSYS (JR2), SWDIO (JR9) and SWDCLK (JR10).
2. Meter: VSYS to GND above 1 kΩ. VSYS isn't joined to the pad beside it (JR7, I2C data). SWDIO and SWDCLK aren't joined to
   GND, to VSYS or to each other.
3. Supply **3.9 V, 50 mA limit**, on VSYS, never the dongle's 5 V. C8 reads 1.80 V.
4. Plug in the dongle and flash it exactly as in [part 5](#5-power-then-flash), from `./flash.sh check` on.

The light sensor and Bluetooth are on this island. Motion, charging and the battery are on the power island, so they come with
the whole pod. In both chip simulators the released software starts and keeps running with the power island missing.

## 3. Solder the flex

Which pad goes to which, traced on the manufactured flex and both boards:

![Connection map from the big board's pads JR1 to JR10, through the flex, to the small board's pads JP1 to JP10](images/flashing/connection_map.png)

To flash through the flex, both islands must be on it. The 5 V contact feeds only the power island, and that island makes the
supply for the radio. With the radio island alone on the flex, nothing turns on.

Follow [section 3 of build, assembly and test](build-assembly-test.md#3-pod-flex-to-islands), and practise on a spare flex.
In short, for the v0.1 flex in hand: **open its film over the 20 solder holes first**, because solder would not join through
the closed film (a v0.2 flex comes open and has its ends marked). Then
both islands bottom side up, the flex on top with its five gold contacts facing you, and the two outer contacts (SWDIO,
SWDCLK) at the **power** end: the small island, not the big one with the optical sensor. Solder each hole with a fine tip. No hot air. The flex can stay flat for the first flash. If you
only want a bench pod, the same section shows how to join the islands with wires instead.

> **Check the direction before you solder and again before you power it.** The flex also fits turned end for end, and then 5 V
> lands on the radio island's GND. If flex VIN reads
> under 1 Ω to C30 GND, the flex is the wrong way round: don't connect the supply or the dongle.

The pads under the flex can't be seen, so prove every joint with the meter:

| Measure | Where | Good |
|---|---|---|
| GND joined | C30 GND to C50 GND | under 1 Ω |
| VSYS joined | C30 + to C51 + | under 1 Ω |
| VIN joined | flex VIN to C50 + | under 1 Ω |
| SWDIO, SWDCLK joined, power end | flex contacts to D12 pin 1 and D13 pin 1 | under 1 Ω |
| SDA, SCL joined | U11 pins 14 and 13, each to C8 + | about 4.7 kΩ |
| VIN to GND | flex contacts | above 1 kΩ |
| VIN to SCL; VSYS to SDA | flex VIN to U11 pin 13; C30 + to U11 pin 14 | not a short |
| SWDIO and SWDCLK to GND, to VIN and to each other | flex contacts | not a short |

## 4. Wire it up

Supply **off**, dongle **unplugged**, and **no cell** on the pod. Connect GND first.

| Flex contact | Goes to |
|---|---|
| GND, either one | supply −, and GND on the dongle |
| VIN, the middle of the three in a row | supply +, 5.0 V, 50 mA limit |
| SWDIO | dongle 0.17 |
| SWDCLK | dongle 0.20 |

Nothing else, and above all not the dongle's VBUS, which is 5 V with no current limit.

**Solder wires to these contacts only on a pod you keep for the bench.** The same contacts charge the pod and sit on the
skin side. For a pod that will be worn, use the [programming jig](flashing-and-test.md#programming-jig) with spring pins.

## 5. Power, then flash

1. Supply on, dongle still unplugged. Check:

   | Reading | Good |
   |---|---|
   | Supply current | under 20 mA |
   | VSYS at C30 | about 4.5 V |
   | 1.8 V at C8 | 1.80 V |

   Anything else: supply off, and find out why before you go on.
2. Plug the dongle into USB. From `firmware/flasher/`, see whether the chip answers. This only reads:

   ```bash
   ./flash.sh check
   ```

3. Program the pod. This erases the chip, writes the bootloader and the firmware, verifies them, checks that the debug port
   stays open and starts the pod:

   ```bash
   ./flash.sh pod atrium-pod-0.3.0-merged.hex
   ```

Every run ends with **DONE** or **STOP**. Keep the supply on from erase to finish: a power cut in between can lock the chip
again, and you then start step 3 over.

4. Look for **Atrium** in the app (the `pod` APK) or in nRF Connect. The pod accepts a new phone for 60 seconds after it
   boots, so start the scan first, then switch the 5 V off and on.

## If it says STOP

| Message | Do this |
|---|---|
| The flasher is not on USB | Plug the dongle in again. Try another port |
| The flasher's pins are not at 1.8 V | Disconnect the pod at once and repeat part 1 |
| No answer from the chip | Measure 1.80 V at C8. Check that SWDIO and SWDCLK are not swapped. Then suspect the joint at the radio end |
| Not the expected chip | You are connected to something other than a pod. Nothing was erased |
| UICR … expected 0xFFFFFF5A | The file is not a bench build. Use the released file, or build with `firmware/tests/fw.sh build` |

## The cell comes last

Fit the cell only after the pod has been checked, powered and flashed, with the supply and the dongle disconnected.
Reversed, it can destroy the charger: **+ goes to BT1** (beside C60) and **− to BT2** (beside C50). Follow
[section 5 of build, assembly and test](build-assembly-test.md#5-pod-fitting-the-cell-the-risky-joint).

The pod stays off after the cell is fitted. That is normal: the charger starts in its shipping mode, and 5 V on VIN wakes
it. To charge it, use [two pogo pins](pogo-charging.md).

## Later updates

After this first flash, the app updates the pod over Bluetooth. You need the flasher again only to recover a pod.

The flasher's source and its build steps are in [`firmware/flasher/`](../firmware/flasher/README.md).
