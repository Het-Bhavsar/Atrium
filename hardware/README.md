# Hardware

Every board of the Atrium EVT build: the two pod islands, the flex that joins them, a panel of both islands for
ordering, and the charging-case board. All dimensions are in mm.

**Made, in hand since 1 January 2027:** the radio and power islands, on the 1 × 2 panel and assembled and X-rayed by JLCPCB;
the flex jumpers; and the charging-case board. The pod boards are in bring-up: see
[getting started](../docs/getting-started-nordic.md). The case board comes next:
[section 9](../docs/build-assembly-test.md#9-charging-case). No pod has been programmed yet.

<p align="center">
  <img src="../docs/images/plates/layout_islands.jpg" alt="Radio and power island layouts, top and bottom" width="100%">
</p>

<p align="center">
  <img src="../docs/images/plates/layout_flex.jpg" alt="Flex jumper layout, top and bottom" width="100%">
</p>

<p align="center">
  <img src="../docs/images/plates/layout_case.jpg" alt="Charging case board, top" width="100%">
</p>

<p align="center">
  <img src="pod/islands-panel/Pod_Islands_Panel_render.png" alt="Islands panel, top and bottom" width="100%">
  <br><sub>The islands panel: 20 pods, 1,040 placements, one order.</sub>
</p>

<p align="center">
  <img src="../docs/images/plates/boards.jpg" alt="The islands joined by the flex jumper" width="100%">
</p>


| Board | Build | Folder |
|---|---|---|
| [Radio island](https://ecadforge.app/?url=https%3A%2F%2Fgithub.com%2FHet-Bhavsar%2FAtrium%2Fblob%2Fmain%2Fhardware%2Fpod%2Fradio-island%2Fpcb%2FAtrium_Radio_Island.PcbDoc&view=pcb) | 6-layer HDI 1+4+1, 0.82 mm, JLC06081H-2313, ENIG. nRF52832 WLCSP, MAXM86161A, chip antenna | `pod/radio-island/` |
| [Power island](https://ecadforge.app/?url=https%3A%2F%2Fgithub.com%2FHet-Bhavsar%2FAtrium%2Fblob%2Fmain%2Fhardware%2Fpod%2Fpower-island%2Fpcb%2FAtrium_Power_Island.PcbDoc&view=pcb) | Same stack. BQ21061 charger, AP6683 protection, LSM6DSV16BX IMU, 1.8 V LDO | `pod/power-island/` |
| [Flex jumper](https://ecadforge.app/?url=https%3A%2F%2Fgithub.com%2FHet-Bhavsar%2FAtrium%2Fblob%2Fmain%2Fhardware%2Fpod%2Fflex-jumper%2Fpcb%2FAtrium_Flex_Jumper.PcbDoc&view=pcb) | 2-layer polyimide, 0.11 mm finished (JLC 25 µm core), ENIG both sides, 0.10 mm stainless stiffener bonded by JLC (SUS430 requested), 4 pin holes; no parts. Now v0.2: film open at both ends, ends marked | `pod/flex-jumper/` |
| Islands panel | Both islands, 4 × 5 sets (83 × 71 mm), tabs and mouse bites, for one PCB and PCBA order | `pod/islands-panel/` |
| Islands panel, 1 × 2 | The same panel cut to 2 sets (26 × 35.6 mm): 2 pods per panel. **The first boards were made from it** | `pod/islands-panel-1x2/` |
| **Rigid-flex pod board, next build** | Both islands and the flex as one board, so it arrives connected. 6-layer rigid-flex, 0.82 mm. Layout done, ready to quote; not made yet ([factory notes](pod/rigid-flex/README.md)) | `pod/rigid-flex/` |
| Charging case | 2-layer FR-4, 0.8 mm. CH32V003, BQ24040 charger with cell-temperature cut-off, TPS61023 boost, SY6280 limit, USB-C | `case/charging-case/` |

Each board folder has the same three parts:

| Folder | Files |
|---|---|
| `schematic/` | One PDF with every page; an SVG and a `.SchDoc` (Altium format) per page |
| `pcb/` | `.PcbDoc` (Altium format), a PDF with every layer, the 3D model (STEP) and top and bottom renders |
| `production/` | Gerbers and drills (zip), BOM and pick-and-place (CSV, LCSC part numbers), IPC-D-356A netlist |

The `.SchDoc` and `.PcbDoc` files are exported from EasyEDA Pro. They open in Altium Designer, and KiCad imports them
(File → Import Non-KiCad Project). The PDFs, Gerbers and CSVs need no EDA tool.

Also here:

| Path | Contents |
|---|---|
| `design-data/netlist/` | The logical netlists the schematics were captured from (YAML) |
| `design-data/pinmap/` | nRF52832 pin map, shared with the firmware board files |
| `design-data/constraints/` | PCB rules (stack, impedance, RF, EMC) and flex rules |
| `design-data/outline/` | Board outlines and keep-outs (DXF, SVG) |
| `simulation/` | Simulation reports and plots: RF chain, CPWG impedance, link budget, optics, power, charging tolerance, thermal, assembly |
| `stencil-report.md` | Stencil area ratios for every board |
| `easyeda/` | The native EasyEDA Pro project with every board, the editable source of all of the above |

## Schematics at a glance

One topic per page, drawn in titled boxes with a short note in each, and net names instead of long wires. The full
pages are in each board's `schematic/` folder: one PDF per board, and an SVG and a SchDoc per page.

**Radio island**, 3 pages: processor and Bluetooth radio; clock, antenna and 1.8 V supply; optical sensor, temperature
and flex pads.

<p align="center">
  <img src="../docs/images/schematics/radio-1.png" alt="Radio island: processor and Bluetooth radio" width="49%">
  <img src="../docs/images/schematics/radio-3.png" alt="Radio island: optical sensor, temperature and flex pads" width="49%">
</p>

<p align="center">
  <img src="../docs/images/schematics/radio-2.png" alt="Radio island: clock, antenna and 1.8 V supply" width="70%">
</p>

**Power island**, 2 pages: charger and cell; motion sensor and flex pads.

<p align="center">
  <img src="../docs/images/schematics/power-1.png" alt="Power island: charger and cell" width="49%">
  <img src="../docs/images/schematics/power-2.png" alt="Power island: motion sensor and flex pads" width="49%">
</p>

**Flex jumper**, 1 page: every track with all its pads.

<p align="center">
  <img src="../docs/images/schematics/flex-1.png" alt="Flex jumper" width="70%">
</p>

**Charging case**, 5 pages: USB-C input and cell charger; 5 V for the pod; controller; pod current and programming
link; lid sensor, button and light.

<p align="center">
  <img src="../docs/images/schematics/case-1.png" alt="Charging case: USB-C input and cell charger" width="49%">
  <img src="../docs/images/schematics/case-2.png" alt="Charging case: 5 V for the pod" width="49%">
</p>

<p align="center">
  <img src="../docs/images/schematics/case-4.png" alt="Charging case: pod current and programming link" width="49%">
  <img src="../docs/images/schematics/case-3.png" alt="Charging case: controller" width="49%">
</p>

<p align="center">
  <img src="../docs/images/schematics/case-5.png" alt="Charging case: lid sensor, button and light" width="70%">
</p>

## Ordering

- **Pod:** order an islands panel (`pod/islands-panel-1x2/` for a few pods, `pod/islands-panel/` for 20 at a time; read the
  order notes) and the flex jumper. The flex has no
  parts, so it needs no assembly.
- **Flex v0.2 order note:** tell the fab that the bottom coverlay is **open over both landing ends on purpose**, one window
  per end, with the vias inside it exposed. JLCPCB advises covering vias and drops coverlay strips under 0.5 mm, so
  expect a question and check its production file. v0.2 has not been made yet; the first pods use
  [v0.1](../legacy/flex-v0.1/).
- **Case:** order `case/charging-case/production/` as a one-sided PCBA with a 0.10 mm stencil. The four pogo pins
  (P1–P4) are bare pads on the board and not in the BOM: buy and solder them separately once the part is chosen (O-40).
- Build, flash and test steps are in [`docs/build-assembly-test.md`](../docs/build-assembly-test.md).

## Checks

- Every board was routed by hand. EasyEDA DRC: radio and power islands 0 errors; panel 0 errors. Charging case: two
  items inside the USB-C footprint (the maker's land pattern, accepted). Flex v0.2: 0 errors, and its copper, drills and outline are identical to the v0.1 that was made. JP6 was joined to ground only
  through the power island; since 2026-11-10 a bottom-layer track ties it to the flex ground pour, so the bare flex
  passes a continuity test against its own netlist and the power island has two ground pads.
- Paste apertures were checked per pad for area ratio and the fine-pitch ones enlarged in the released paste layers.

## Licence

Copyright 2026 Het Bhavsar.

This source describes Open Hardware and is licensed under the CERN-OHL-S v2.

You may redistribute and modify this source and make products using it under the terms of the CERN-OHL-S v2
(<https://ohwr.org/cern_ohl_s_v2.txt>). This source is distributed WITHOUT ANY EXPRESS OR IMPLIED WARRANTY,
INCLUDING OF MERCHANTABILITY, SATISFACTORY QUALITY AND FITNESS FOR A PARTICULAR PURPOSE. Please see the CERN-OHL-S
v2 for applicable conditions.

Source location: <https://github.com/Het-Bhavsar/Atrium>

As per CERN-OHL-S v2 section 4, should you produce hardware based on this source, you must where practicable maintain
the Source Location visible on the external case of the Atrium pod or case, or other products you make using this
source.

Full licence text: [`LICENSE`](LICENSE).
