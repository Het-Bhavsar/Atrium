# Flasher: a 1.8 V SWD probe from the nRF52840 Dongle

Turns Nordic's nRF52840 Dongle (PCA10059) into a CMSIS-DAP probe with 1.8 V pins, and programs a pod with it through
OpenOCD. **To use it, follow [getting started with the Nordic dongle](../../docs/getting-started-nordic.md).** This page is
about what is in the folder.

| File | What it is |
|---|---|
| `prebuilt/atrium-flasher-nordic-dongle.zip` | The firmware, packed for the dongle's own USB bootloader |
| `prebuilt/atrium-flasher-nordic-dongle.hex` | The same firmware as a plain hex file |
| `flash.sh` | `status`, `check` and `pod`: runs OpenOCD and ends with DONE or STOP |
| `atrium.tcl` | The steps OpenOCD runs: erase, unlock, chip check, write, verify, UICR check |
| `src/`, `app.overlay`, `prj.conf`, `CMakeLists.txt`, `build.sh` | The firmware source, for Zephyr v4.5.1 |
| `tests/` | Tests that need no hardware |

## How it works

- At its first start the firmware sets the chip's pin supply to 1.8 V (UICR.REGOUT0), restarts and measures it. Outside
  1.70–1.95 V it appears on USB as "SWD probe BLOCKED" and keeps both pins disconnected.
- P0.17 is SWDIO and P0.20 is SWDCLK. The green LED blinks slowly when ready and fast when blocked.
- It leaves the dongle's bootloader alone, so you can load other firmware again with the RESET button. The 1.8 V setting
  stays; going back to 3.3 V needs an erase of UICR, which also holds the bootloader's address.
- `atrium.tcl` looks at the chip before it erases anything and stops if it is not an nRF52832. A locked chip can't be
  identified before the erase, so connect nothing but a pod.

## Tests

From `firmware/flasher`:

```bash
tclsh tests/test_atrium.tcl
```

```bash
cc tests/test_volts.c -o /tmp/test_volts && /tmp/test_volts
```

| Check, 1 January 2027 | Result |
|---|---|
| Programming steps against a pretend chip | All pass |
| Voltage rules | All pass |
| Firmware in a simulator (Renode), seven voltage cases | All pass. The simulator has no USB hardware |
| Firmware on a real dongle | Runs; 1.811–1.814 V by its own reading, 1.813 V on a meter; OpenOCD connects to it |
| Programming a real pod | Done on 2 January 2027: erased, firmware 0.3.0 written and verified, and the pod runs |

## Build

Only needed to change it. `build.sh` says what it expects; the prebuilt hex is exactly what it makes. To pack a new hex for
the dongle:

```bash
nrfutil nrf5sdk-tools pkg generate --hw-version 52 --sd-req 0x00 --application zephyr.hex --application-version 1 flasher.zip
```

## Licence

Apache-2.0 (see [`../LICENSE`](../LICENSE)). Copyright 2027 Het Bhavsar. Zephyr is Apache-2.0; see
[`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md).
