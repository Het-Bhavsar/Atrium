# EasyEDA Pro project

`Atrium_EVT.epro2` is the native EasyEDA Pro project the boards were drawn in: the editable source for every schematic
and layout in `hardware/`, with one topic per schematic page. The `.SchDoc` and `.PcbDoc` files beside each board are exports of it.

| Board in the project | Released as |
|---|---|
| Radio_Island | `pod/radio-island/` |
| Power_Island | `pod/power-island/` |
| Flex_Jumper | `pod/flex-jumper/` |
| Pod_Islands_Panel | `pod/islands-panel/` |
| Pod_Islands_Panel_4x5_PCB_1 | `pod/islands-panel-1x2/`: the panel the first boards were made from |
| Pod_Islands_Panel_4x5_PCB_2 | `pod/rigid-flex/`: the next build, both islands and the flex as one board |
| Pod_Join_Panel_1x2_PCB | A study, not released: the two islands held in place for a separate flex. The rigid-flex board replaces it |
| Charging_Case | `case/charging-case/` |
| zArchive_Pod_old_rev, zArchive_Case_old_rev | The superseded Rev B.1 pod and case (see `legacy/rev-b1/`) |

Open it in EasyEDA Pro 4.1 or later (desktop or [pro.easyeda.com](https://pro.easyeda.com)) by importing it as a project. It carries its own copies of every symbol, footprint and device, so it opens without the online
library. Exported with EasyEDA Pro 4.1.140.
