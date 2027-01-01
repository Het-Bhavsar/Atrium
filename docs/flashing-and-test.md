# Flashing and test

How to reach the pod's SWD port, bring up a new pod and test it in production. This page is the reference. **If it is your
first pod, follow [getting started with the Nordic dongle](getting-started-nordic.md) instead.**

![Flashing the pod: jig, probe, supply and the five base pads](images/flashing/pod_flashing_setup.png)

## Flashing pins

Five ENIG pads on the flex bottom show through the base: **VIN, GND_A, GND_B, SWDIO and SWDCLK** (coordinates in [architecture.md](architecture.md#contacts-base-skin-side)). Programming uses four of them: VIN, one GND, SWDIO and SWDCLK. They are recessed in the base holes (base 0.35 mm plus 0.03 mm bond).

- **Logic level is 1.8 V.** Any of these works:

  | Probe | Notes |
  |---|---|
  | Nordic nRF52840 Dongle with [`firmware/flasher/`](../firmware/flasher/README.md) | Cheapest. Its pins run at 1.8 V, so it needs no VTref |
  | SEGGER J-Link | Follows VTref: feed it 1.8 V. Also gives RTT logs. Cheap clones may drive 3.3 V whatever VTref says: measure first |
  | nRF52 / nRF53 DK, Debug-out header | Senses VTG. Development use only |

  Don't connect a fixed 3.3 V probe without a level shifter. The WCH-LinkE is one of those; it is for the charging case.
- The pod has no VTref pad. For a J-Link, the jig powers the pod from **VIN = 5 V** (the BQ21061 brings up VSYS and the 1.8 V rail) and feeds **1.8 V** from its own regulator into the probe's VTref.
- **Both islands must be on the flex.** VIN reaches only the power island, which makes VSYS for the radio.
- SWD is reachable whenever VIN is present, even with a flat or missing cell: the BQ21061 runs the system from VIN through PMID.

The path, checked net by net on the fabricated copper (IPC-D-356 netlists, 2026-11-17):

| Signal | nRF52832 ball | Radio landing | Flex | Base contact | Power landing |
|---|---|---|---|---|---|
| SWDIO | G1 | JR9 | JR9 to P3 to JP1 | P3 (6.70, 3.30) | JP1, ESD D12 |
| SWDCLK | F1 | JR10 | JR10 to P4 to JP10 | P4 (6.70, 7.70) | JP10, ESD D13 |
| VIN | - | - | P1 to JP3 | P1 (10.45, 5.50) | JP3, charger IN |
| GND | VSS | JR1, JR3, JR6 | P2, P5 | P2 / P5 (8.25 / 12.65, 5.50) | JP6, JP9 |

nRESET (P0.21, ball H1) goes to a test pad on the radio island only; `recover` and `program` don't need it.

## Programming jig

CAD in `mechanical/programming-jig/` (STEP, STL, drawings).

- The nest is the pod outline + 0.20 mm, 2.0 mm deep. Put the pod in **window end toward the arrow**.
- Four spring pins in Ø1.7 mm holes, **0.3 N or less each** with a round or flat tip of Ø0.7 mm or less. P75-class probes were the first idea; many push harder than the contacts are designed for, so check the force first (O-67). The same jig [charges the first pods](pogo-charging.md). Bed-of-nails style: the probes come up from below, and a lid or a finger holds the pod down.
- Wiring: VIN to 5 V through a 100 mA current limit; GND; SWDIO / SWDCLK to the probe; the jig's 1.8 V LDO to the probe's VTref.

## Probe points

The only dedicated test pads on the pod are the five base contacts, **TP1** (nRESET, Ø0.6 mm, radio island top) and **TP2** (MAXM86161 GPIO, 0.5 mm, radio island bottom). Every other net is probed on a part's pad. Positions are in the pod frame (top view, mm), read from the fabricated copper (IPC-D-356, 2026-12-01).

| Net | Probe here | Side | Pad (mm) | Reachable |
|---|---|---|---|---|
| VIN | base contact P1 (10.45, 5.50) | base | Ø1.0 | always |
| GND | base contacts P2 / P5 (8.25 / 12.65, 5.50) | base | Ø1.0 | always |
| SWDIO, SWDCLK | base contacts P3 (6.70, 3.30), P4 (6.70, 7.70) | base | Ø1.0 | always |
| VSYS | C30 pad 1 (16.57, 1.29), radio; C51 pad 1 (1.93, 7.03), power | top; bottom | 0.50 × 0.54 | shell off |
| VDD_1V8 | C8 pad 1 (14.28, 4.15) or C5 pad 1 (14.22, 8.15), radio | top | 0.37 × 0.32 | shell off |
| VDD_IMU | C60 pad 1 (1.92, 3.58), power | top | 0.37 × 0.32 | shell off |
| BQ21061 VDD | C53 pad 1 (2.44, 3.44), power | bottom | 0.50 × 0.54 | before the flex is soldered |
| Cell + / − | BT1 (3.46, 3.20), BT2 (3.46, 7.80), power | top | 1.0 × 1.2 | shell off |
| nRESET | TP1 (17.05, 8.90), radio | top | Ø0.6 | shell off |
| I2C SDA / SCL | U11 pins 14 / 13 (3.23, 6.00 / 5.50), power | top | 0.28 × 0.50 | shell off |
| CHG_PG | R3 pad 2 (14.70, 8.40), radio | top | 0.30 × 0.32 | shell off |
| Any jumper net | landing pads JR1-JR10, JP1-JP10 | island bottom | 0.45 × 0.50 | before the flex is soldered |

- All of these are below the 0.8 mm that a production spring probe needs. They are bench points for a needle probe under a microscope; the end-of-line test uses only the five base contacts, and reads everything else through firmware.
- **A radio island can be flashed on its own**, before the flex is soldered: 3.0-4.5 V on JR2 (VSYS), ground on JR1 / JR3 / JR6, SWDIO on JR9, SWDCLK on JR10 (island bottom, pads in the netlist). Use it to prove the nRF52832, crystal and radio before reflow to the flex.

## First power-up (EVT bring-up)

1. Before power, measure resistance from VIN, VSYS and VDD_1V8 to GND. All should read > 1 kΩ.
2. Connect a current-limited 5 V supply (50 mA limit) to VIN and GND, in the jig or with wires on a bench-only pod, with no probe connected. VIN current should settle under 20 mA with the cell disconnected.
3. Measure VSYS (4.5 V) and VDD_1V8 (1.80 V). The boards have no pads for these rails: probe the capacitor pads in [Probe points](#probe-points) with a fine needle probe, before the shell goes on.
4. Flash the release image ([guide](getting-started-nordic.md)). For logs, use a J-Link: `nrfutil device recover`, then the bring-up build (`firmware/tests/fw.sh debug` writes `firmware/build/debug/atrium_pod_debug.hex`: RTT logs, no MCUboot, debug port kept open).
5. Watch RTT: all three I2C devices answer (the BQ21061 only while VIN is present), TH1 and TH4 read near room temperature, and VSYS is sensible.
6. Disconnect everything and fit the cell ([how](build-assembly-test.md#5-pod-fitting-the-cell-the-risky-joint)). It stays off until VIN wakes it. Check that CHG_PG goes low on VIN, that the charge current is about 15 mA once the firmware sets ICHG, and that charging terminates.
7. RF: a conducted test through a pigtail at the pi-match pads, then OTA RSSI with a phone (the pod advertises as "Atrium").

## Programming the nRF52832

Build with `firmware/tests/fw.sh build` (Docker, Zephyr v4.4.2). It writes `firmware/build/atrium_pod_merged.hex` (MCUboot and the signed app) for SWD and `firmware/build/src/zephyr/zephyr.signed.bin` for BLE updates. It then checks that the signed image's header version and the Firmware Revision string inside it both match `firmware/src/VERSION`. The ready-made file is `atrium-pod-0.2.0-merged.hex` on the [release page](https://github.com/Het-Bhavsar/Atrium/releases/tag/v0.2.0-evt).

**With the Nordic dongle**, from `firmware/flasher/`:

```bash
./flash.sh pod ../build/atrium_pod_merged.hex
```

**With a J-Link or a DK:**

```bash
nrfutil device recover
```

```bash
nrfutil device program --firmware firmware/build/atrium_pod_merged.hex --options chip_erase_mode=ERASE_ALL
```

```bash
nrfutil device reset
```

With nrfjprog the same steps are `nrfjprog --recover`, `nrfjprog --program firmware/build/atrium_pod_merged.hex --chiperase --verify` and `nrfjprog --reset`. `west flash` from the build directory also works. [VERIFY the option names with `nrfutil device --help` before scripting a jig.]

- **Flash map** (512 KB): MCUboot 0x00000 (32 KB), slot 0 0x08000 (220 KB), slot 1 0x3F000 (220 KB), settings and bonds 0x76000 (8 KB), log 0x78000 (32 KB).
- **Debug access.** The pod's nRF52832 is build code Gx0 (revision 3): its debug port is locked unless UICR.APPROTECT (0x10001208) holds 0x5A and the firmware copies that into APPROTECT.DISABLE at start-up, which this build does (`CONFIG_NRF_APPROTECT_USE_UICR`). An erased UICR means locked, and a chip erase leaves it erased. So bench images carry the word themselves: `fw.sh build` (development key) and `fw.sh debug` merge `firmware/boards/atrium/atrium_pod/uicr_debug_open.hex`, and `firmware/tests/check_uicr.py` fails the build if it is missing. After programming, read it back once: `nrfjprog --memrd 0x10001208` (or `nrfutil device read --address 0x10001208`) should show `FFFFFF5A` [VERIFY on the first pod, with a power cycle and a second connect]. A build signed with a production key leaves the word out, so those pods lock at their first power cycle; `recover` always works, and wipes the chip. Whether shipped pods also set `CONFIG_NRF_APPROTECT_LOCK` is a DVT decision.
- **Resets.** Use `nrfutil device reset` (a soft reset): it keeps the debug session. A pin reset, a power cycle, a brown-out or a watchdog reset (the firmware runs a 15 s watchdog; it pauses while a debugger holds the CPU) re-locks a pod that has no 0x5A in UICR. Do not reset between `recover` and `program`.
- **Signing key.** Production builds must be signed with your own ECDSA P-256 key: `ATRIUM_SIGNING_KEY=/path/to/atrium-ecdsa-p256.pem firmware/tests/fw.sh build`. Without it the build uses MCUboot's public development key, which is for bench units only. A pod accepts BLE updates signed with the key it was flashed with. Never commit a key.
- **Version.** The image is 0.3.0 (`firmware/src/VERSION`); the DIS Firmware Revision reads `0.3.0+<commit>`.

## Programming the charging case

![Flashing the charging case: TP1 SWIO, TP2 VDD and TP3 GND to a WCH-LinkE](images/flashing/case_flashing_setup.png)

The case MCU is a CH32V003 on a single-wire debug interface (SWIO), programmed with a WCH-LinkE and `minichlink` through TP1 (SWIO, PD1), TP2 (the board's VDD rail, fed with 3.3 V from the WCH-LinkE) and TP3 (GND) on the case board, before the case is closed, with no cell fitted when TP2 is used: `minichlink -w firmware/case/build/atrium_case.bin flash -b`, then the user option byte once per board: **USER = 0xDE**, which gives the hardware watchdog and PD7 as a GPIO (`minichlink -w case_ob.bin option`, the 16 bytes under "Flashing" in [`firmware/case/README.md`](../firmware/case/README.md)), and a power cycle. Do not run `minichlink -D` after it: on a WCH-LinkE that writes USER 0xFF and puts the watchdog back in software mode. Then run the short test: POGO_VIN to GND through 1 Ω, with VIN_EN falling within 50 ms on a scope. Build steps are in the same README. The case has no field update path.

## Field updates

MCUboot with two 220 KB slots, updated over BLE (SMP / mcumgr). The SWD pads are the recovery path if a bootloader is ever bricked. The charging case can also reset the pod over SWD (see [charging-case.md](charging-case.md)).

## Production test (per pod)

| Step | Check | Limit |
|---|---|---|
| 1 | VIN current, cell disconnected | < 20 mA |
| 2 | Flash and verify | Pass |
| 3 | I2C IDs (IMU 0x71 WHO_AM_I, the LSM6DSV16BX; MAXM86161A PART_ID 0x36, BQ21061 STAT0 readable) | Pass |
| 4 | TH1, TH4 vs ambient | ±1.0 °C |
| 5 | Charge current at the 15 mA setting | 13–17 mA |
| 6 | RSSI at 1 m vs a golden pod | Within 4 dB |
| 7 | Ship mode, then wake on VIN | Pass |

The full end-of-line sequence, with the PPG and seal checks, is in [build-assembly-test.md](build-assembly-test.md#10-end-of-line-tests).
