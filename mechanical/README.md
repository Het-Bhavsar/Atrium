# Mechanical

The enclosure parts of the Atrium EVT build, as drawings, solid models and meshes. Design notes are in
[`docs/mechanical.md`](../docs/mechanical.md).

<p align="center">
  <img src="../docs/images/renders/pod_studio_dimensions.png" alt="Pod studio render with dimensions" width="100%">
</p>

<p align="center">
  <img src="../docs/images/plates/pod_exploded_infographic.jpg" alt="Exploded view of the pod with each part labelled: shell, chip antenna, nRF52832, radio island, power island, cell, flex, stiffener, base and optical window" width="100%">
</p>

<p align="center">
  <img src="renders/hero_pod_three_quarter.png" alt="Pod, three-quarter view" width="49%">
  <img src="renders/hero_on_plinth.png" alt="Pod on the Plinth" width="49%">
  <img src="renders/case_section_button.png" alt="Charging case section through the button" width="49%">
  <img src="renders/packaging_open.png" alt="Packaging, open" width="49%">
</p>

<p align="center">
  <img src="renders/routed_boards_section_y5.png" alt="Section through the pod with the routed boards and cell" width="100%">
  <br><sub>Section through the closed pod: shell, both islands, the flex and the cell.</sub>
</p>

<p align="center">
  <img src="../docs/images/drawings/pod_shell_drawing.png" alt="Pod top shell drawing" width="49%">
  <img src="../docs/images/drawings/case_tub_drawing.png" alt="Case tub drawing" width="49%">
  <br><sub>Every part has a dimensioned drawing in its <code>drawings/</code> folder.</sub>
</p>


| Folder | Parts |
|---|---|
| `pod/` | Top shell, base plate, window gasket, skin pad; assemblies (on the pad, in the skin, with routed boards); `reference-bodies/` for the cell, islands, flex, optical module and stiffener |
| `case/` | Tub, deck, lid, button and light pipe; the full assembly; the case PCB outline (DXF) |
| `plinth/` | Plinth housing and the pod on the Plinth |
| `programming-jig/` | Jig that holds a pod on its contacts, to flash it and to [charge the first pods](../docs/pogo-charging.md) |
| `flex-holder/` | Holder for connecting the flex to the two boards: [how it works](#flex-holder) |
| `packaging/` | Box, pulp tray and card insert |
| `motion/` | One moving 3D model of everything: [see it move](#see-it-move) |
| `renders/` | Product renders and sections |
| `reports/` | Interference, fit and motion-check results |

Each part folder holds:

| Folder | Format | Use |
|---|---|---|
| `drawings/` | PDF | Reference drawings: four views, overall dimensions, ISO 2768-m general tolerance. The STEP file is the master geometry |
| `STEP/` | STEP AP214 | CAD, CNC, tooling quotes |
| `STL/` | STL | 3D printing: see [which file to print](#which-file-to-print) |
| `GLB/` | glTF binary | Viewing in a browser and product renders |
| `DXF/` | DXF | Die-cut lines for the skin pad and adhesive; case PCB outline and keep-outs |

## See it move

[`motion/GLB/atrium_simulation.glb`](motion/GLB/atrium_simulation.glb) shows the pod built up part by part, then a pod going into
the programming jig, onto the Plinth and into the charging case as its lid opens and closes. Open it in any glTF viewer that
plays animations and choose `all_stations`, or one of the four numbered ones.

Every move was checked for clashes in CAD: [`reports/motion_report.txt`](reports/motion_report.txt). Parts touch only where they
should: the base snap, the ribs that clamp the boards, the spring clips and the lid latch. This is a check of shapes, not of
forces or of printed parts, and it leaves out the spring pins.

## Which file to print

| Part | Filament printer (FDM) | Resin printer (SLA) |
|---|---|---|
| Programming and charging jig | `programming-jig/STL/programming_jig.stl` | Same file |
| Flex holder | `flex-holder/STL/flex_holder.stl` | Same file |
| Pod shell | `pod/STL/pod_shell_fdm.stl` | `pod/STL/pod_shell.stl` |
| Pod base | `pod/STL/pod_base_fdm.stl` | `pod/STL/pod_base.stl` |
| Case and Plinth | `case/STL/`, `plinth/STL/` | Same files |

- **Print the jig first.** Flashing and charging both need it. Measure your spring pin before you print: the four holes are
  Ø1.7 mm as drawn.
- **The `_fdm` pair** has a thicker wall at the rim and a deeper snap, because a 0.5 mm wall with a 0.15 mm groove is too fine
  for a 0.4 mm nozzle. Use both `_fdm` parts together; they don't snap onto the resin parts. They are for checking the fit,
  not for wearing.
- **FDM settings that are a good start:** 0.12 mm layers; shell with its rim on the plate and tree supports inside; base with
  its skin side on the plate and no supports; fan at 100 % and at least 10 s a layer.
- **Checked in CAD, 1 January 2027:** the FDM shell and base clear the boards, flex, optical module and cell, and each other. The
  snap itself is not confirmed on a print yet.

## Flex holder

Holds the two pod boards and the flex in line while you connect them. Gold contacts face up, and POWER and RADIO are written at the
ends, so each board and the flex have one place to go.

<p align="center"><img src="../docs/images/flashing/flex_holder.png" alt="Flex holder with both boards and the flex in place" width="60%"></p>

- **Print:** PLA or PETG, 0.4 mm nozzle, 0.12 mm layers, flat side down, no supports.
- **Use:** boards in first, bottom side up, then the flex. Full steps in [section 3](../docs/build-assembly-test.md#3-pod-flex-to-islands).
- **Checked in CAD, 1 January 2027,** with both routed boards and every part on them: nothing touches, and a flex turned end for
  end doesn't go in. A face-down flex does, so check that you can see the gold. Not printed yet.

## Size and finish

The pod is 20.9 × 11 × 5.45 mm. Production intent for the shell is injection-moulded PC with an NCVM satin metallic
silver finish (non-conductive, because the antenna sits 0.3 mm from the wall); a builder version prints in SLA resin with a
mica silver paint. The base is PC or PA12, the gasket black LSR silicone or TPU 85A.

Licensed under the CERN-OHL-S v2 with the rest of the hardware; see [`LICENSE`](LICENSE).
