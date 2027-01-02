# Build, assembly and test

How the first pods and charging cases are fabricated, assembled, flashed and debugged, step by step, with the checks and simulations behind each step.

**Status, 2 January 2027.** The pod islands are fabricated, assembled and X-rayed, and the flexes are made: steps 1 and 2 of the build order are done for the pod. The charging-case boards are in hand too. The first pod is connected, powered at 5 V and running on the bench, without a cell, it reads a pulse from a fingertip, and it has taken a wireless update. Next: live signals, then the cell. No case is assembled yet. Every `[VERIFY]` is still to be closed on these first boards.

To flash a pod with a Nordic USB dongle, follow [getting started with the Nordic dongle](getting-started-nordic.md).

## Inputs

- **Routed boards:** radio and power islands, flex jumper, charging case. DRC: radio 0, power 0, flex 0 (JP6 tied to the flex ground pour on 2026-11-10), case only two items inside the USB-C footprint (accepted).
- **Mechanical design**, fit-checked against the real board STEPs ([mechanical.md](mechanical.md)).
- **Process checks behind this plan** (reports in `hardware/simulation/`):
  - stencil area ratio per pad, computed from the paste Gerbers per IPC-7525;
  - cell-lead soldering heat, and bottom-side part retention in a second reflow;
  - worn and charging temperature.

**Industry practice this plan follows:**
- Stick-on wearables commonly over-mould or pot the board, hold the cell on PSA foam and never glue the pouch.
- Medical adhesive tapes quote 3 days (silicone / acrylic on a film, for example Solventum 2477P) to 14 days (for example Solventum 4075 / 4076) of wear, with ISO 10993-5/-10 data.
- Cell makers spot-weld tabs at the factory; you solder to the welded tab, never to the cell, at about 350 °C for ≤ 3 s, and keep the cell under about 100 °C.
- Production flashing of nRF52 parts is done through pogo fixtures with a production J-Link and nrfjprog / nRF Util. A DK's on-board debugger is licensed for development only.
- Metallic finishes that pass RF: NCVM on PC. Plating and PVD are conductive.

## Build order at a glance

| # | Pod | Charging case |
|---|---|---|
| 1 | Order the islands (6-layer HDI) and the flex (2-layer PI) from JLC; islands with JLC PCBA, both sides | Order the 2-layer 0.8 mm board with JLC PCBA, one side |
| 2 | Incoming check: X-ray report, visual, island current at 5 V with no cell | Incoming check, visual |
| 3 | Join the flex to both islands, then check every joint with a meter | Flash the CH32V003 over SWIO, then bring up on USB |
| 4 | First power at 5 V, 50 mA through the flex, then flash and bring up | Fit the cell leads through the plated holes, solder |
| 5 | Fit and solder the cell (clip on the tab) | Solder the four pogo pins, then mechanical assembly: tub, PCB, deck, lid |
| 6 | Full test in the programming jig | End-of-line test with a golden pod |
| 7 | Mechanical assembly: shell, gasket, gel, base, perimeter bond | Finish check, packaging |
| 8 | Final test: seal, RF, PPG, charge in the case | |

## 1. Fabrication release

| Board | Fab spec | Notes for an order |
|---|---|---|
| Radio + power islands | JLC06081H-2313, 6-layer HDI 1+4+1, 0.82 mm, ENIG, impedance control (CPWG 0.124 / 0.127), Tg170 | Buried-via and lamination fees are "manual quote". The first boards were made on JLC's own stack-up JLCH060811Y1-1078, with the skip vias split into stacked vias (O-32, O-57). Mask openings on both sides of the six clamp bands. |
| Flex jumper | 2-layer polyimide, 0.11 mm finished (JLC: 25 µm PI core, 1/3 oz Cu, yellow coverlay PI 12.5 / AD 15; ±0.05), ENIG both sides, flat pattern (bend allowances 0.47 / 0.51 mm), 0.10 mm stainless stiffener bonded by JLC on the body (SUS430 requested), 4 NPTH Ø0.60 | Single-copper-layer bend zones, tighter than JLC's rule of thumb on purpose (O-25): order spares. No SMT parts on the flex. |
| Charging case | 2-layer FR-4 0.8 mm (35 µm / 0.71 core / 35 µm), 1 oz, ENIG or lead-free HASL, green or black mask | Vias 0.30 / 0.45 mm, JLC's standard (no via surcharge); two plated 0.8 mm cell-lead holes at (−15.5, ±2.0). **P1–P4 arrive as bare pads:** the pogo pins are not in the BOM (O-40). |

Production files are in each board's `production/` folder: `hardware/pod/radio-island/production/` (`Atrium_Radio_Island_gerber.zip`, `Atrium_Radio_Island_BOM.csv`, `Atrium_Radio_Island_CPL.csv`), `hardware/pod/power-island/production/`, `hardware/pod/flex-jumper/production/`, `hardware/pod/islands-panel/` and `hardware/case/charging-case/production/`.

### 1a. Islands panel (sampling and SMT in one order)

Both 6-layer islands go on one panel so they share one PCB order, one stencil pair and one PCBA setup. The panel is a PCB design of its own in `hardware/pod/islands-panel/`, built from the radio and power island boards. It was checked part by part against both source boards and, as Gerbers, against an independently merged Gerber set: identical except the copper keep-outs at the tab joints. Production files: `Pod_Islands_Panel_gerber.zip` (with the adjusted paste apertures), the panel BOM and CPL, and a panel preview image.

The first boards were made on the smaller `hardware/pod/islands-panel-1x2/` (26.0 × 35.6 mm, 2 pods), cut down from this panel.

- **83.0 × 71.0 mm, 4 × 5 sets = 20 pods**, above JLC's 70 × 70 mm minimum for Standard PCBA. 5 mm frame, 3 mm bar between columns, 3 asymmetric fiducials per side, 4 × 1.152 mm tooling holes.
- **Tabs:** every pod is held at both ends. The radio island hangs from the bar (or the right frame) by two tip tabs at −29° / +28°, inside the copper-free antenna zone. The power island holds to the frame (or the bar) on its left by one tab at 133°, 0.45 mm from U12 and 15° clear of the clamp band. The two islands are joined by two corner tabs. There is only one outer tab on the power island: on the lower arc U10's DSBGA balls and the 0201s sit 0.22–0.32 mm from the edge, too close to cut a tab. Mouse bites 0.50 mm at 0.65 mm pitch, centres 0.30 mm outside the edge (280 per panel). Nearest pad to a tab end: 0.40 mm (radio inner corner).
- **Stiffness check** (islands rigid, tabs as beams, the 0.15 mm web between two bites as the weak link, 2 N nozzle force anywhere on an island): worst deflection 0.93 mm with the radio tips alone, 64 µm with the 133° power tab, 25 µm with a second power tab. The second tab isn't used: its only spot (227°) is 0.22 mm from R50 and 0.31 mm from C53 (0402 MLCC, crack-prone). Ask for board support under the frame and bars on both passes; deflection scales with the nozzle force.
- **Checks on the merged Gerbers:** no copper or paste outside the islands, the panel is one piece of material, and all 1,040 placements (580 top, 460 bottom) land on their own island.
- **Depanel by cutting the tabs, never snapping.** WLCSP / DSBGA balls sit within a few mm of the tabs on a 0.82 mm board. Sand the nubs flush.
- **CPL** matches the PCB tool's own pick-and-place export of the panel (position within 0.002 mm, same side and rotation for all 1,040 parts). An earlier version had D10 / D12 / D13, U2, U12, U13 and L1 wrong by 45–180°; fixed. Still check the fine-pitch parts in JLC's preview: on the first order five parts had to be turned (B-9).

- **Gerbers:** export straight after a pour refill, then render and check them (for the case: both pours solid, the outline one contour, the drill file with 0.2 / 0.6 / 0.8 mm tools).
- **Electrical test:** keep JLC's flying-probe test on.
- **Mask colour on the islands:** black near the optical module cuts stray light into the photodiode [VERIFY against the MAXM86161 layout notes].

## 2. Stencil and SMT

Area ratio = aperture area / (perimeter × foil thickness). It needs to be ≥ 0.66 for a clean release from a laser-cut foil; 0.5–0.66 needs an electropolished or nano-coated foil; below 0.5 the paste won't print.

| Board | Side | Apertures | Worst aperture | AR on 0.08 mm | 0.10 mm | 0.12 mm |
|---|---|---|---|---|---|---|
| Radio | Top | 101 | U1 WLCSP ball 0.17 × 0.17 | 0.57 | 0.46 | 0.38 |
| Radio | Bottom | 49 | U2 DSBGA ball 0.17 × 0.17 | 0.57 | 0.46 | 0.38 |
| Power | Top | 28 | 0201 diode 0.30 × 0.20 | 0.78 | 0.62 | 0.52 |
| Power | Bottom | 55 | U13 DSBGA ball 0.157 (U12's exposed pad prints: see below) | 0.57 | 0.46 | 0.38 |
| Flex | – | – | No parts: **no stencil** | – | – | – |
| Case | Top | 178 | U1 QFN lead 0.60 × 0.20 | 0.96 | 0.77 | 0.64 |

The table gives the apertures as designed, before the changes below.

**Decisions**
- **Islands: 0.08 mm electropolished foil** (nano-coated if JLC offers it [VERIFY]), with the fine-pitch apertures opened up in the paste Gerbers (done 2026-11-09):
  - U1 nRF52832 (0.4 mm pitch, 0.17 mm pads): 0.21 mm, AR 0.70 on the 0.08 foil.
  - U10 BQ21061 (0.4 mm, 0.20 mm pads): 0.22 mm, AR 0.69.
  - U2 / U13 TPS7A02 (0.35 mm, 0.157 mm pads): 0.20 mm, AR 0.67.
  - **U12 AP6683 exposed pad:** the full 0.48 mm opening (100 %) can float a 1 × 1 mm DFN, so it is trimmed to 0.38 mm (about 63 %) [VERIFY against the AP6683 land pattern, O-22].
  - **How:** the PCB tool keeps one paste expansion per board and drops per-pad paste edits on reload, so the change is made in the exported paste layers. Only the listed pads are scaled, the pad count is checked against the design, and the area ratios are re-checked per IPC-7525 before the Gerbers are zipped. The Gerbers in each `production/` folder already include the change.
- **Case: 0.10 mm foil**, no changes (worst AR 0.77).
- **Flex:** don't order a stencil. Its bottom paste layer covers the five ENIG skin contacts, which must stay solder-free (corrosion, O-12). Its top paste layer is the jumper landing, which is soldered after PCBA (section 3).
- **Double-sided islands:** both sides go through reflow, and the second-pass parts hang upside down. The retention simulation puts every bottom-side part far below the 30 g/in² limit (MAXM86161 6.7, BQ21061 3.8, AP6683 2.2), so no glue dots are needed.
- **Reflow:** SAC305, peak 240–250 °C, 45–75 s above liquidus. Bake moisture-sensitive parts before reflow if their bags are open (MAXM86161 and the WLCSP MSL [VERIFY]).
- **Inspection:** ask for X-ray on U1, U2, U10, U13 and the MAXM86161 (OLGA-14, hidden pads). AOI on the rest.
- **JLC built the first islands with all of this:** 0.4 mm-pitch WLCSP, 0.35 mm DSBGA, 0201 parts on both sides of an 0.8 mm HDI board and the OLGA optical module. On the X-ray every ball is present. Some gaps are hidden behind other parts, so the resistance checks in section 4 come before any power.
- **Flux and cleaning:** no-clean paste, but keep flux off the MAXM86161 window. Leave its protective film on until final assembly [VERIFY the module ships with one]; clean with IPA if needed.

## 3. Pod: flex to islands

These steps are for the boards in hand. In the next build the islands and the flex are [one rigid-flex board](../hardware/pod/rigid-flex/README.md), and this section goes away.

The flex has 10 landing pads at each end (JP1–10 power, JR1–10 radio) that solder to the matching pads on the island bottoms.
- **At PCBA:** the island paste layers include the landing pads, so the islands should come back with solder on them. Check on arrival and tin any bare pad.
- **Which flex you have:** the flexes in hand are **v0.1**, with closed film and no marks at the ends. **v0.2** (2027-01-01, not made yet) has the film open at both ends and RADIO and POWER printed on it. With v0.2, skip step 3.
- **Join (EVT, by hand):**
  1. Cut the islands out of the panel first, never snap them: the two landings are 2.9 mm apart in the panel and 11.59 mm apart on the flat flex.
  2. Put both islands, bottom side up, and the flat flex, top side down, in the printed [flex holder](../mechanical/README.md#flex-holder). It holds both islands at the right distance and keeps the flex in line. The words on it say which end is which: small board at POWER, big board at RADIO, gold contacts facing up. The flex can't go in turned end for end. It does go in face down, so check that you can see the gold.

     ![The flex holder with both islands and the flex in it, gold contacts up](images/flashing/flex_holder.png)

  3. **v0.1 only: open the film on the flex.** Its bottom film (coverlay) covers the 20 solder holes, so an iron can't touch metal through it. Soldering by hand through the closed film was tried on 1 January 2027 and the solder did not join (O-60). Lay the bare flex on a hard surface, contact side up. Under a microscope, scrape the film off the 20 round lands with a new scalpel tip, down to bright metal. Stay inside the lands: never in the bend zones, and at the power end a GND track runs between them.

     ![The 20 lands to open on the flex, and the bend zones to leave alone](images/flashing/flex_open_film.png)

  4. Flux and thinly tin each open land. At the power end the GND track between the lands is bare too, 0.125 mm from VSYS: keep solder off it. Give each of the 20 island pads a small, low dome of leaded solder: the flex pads sit slightly below the film around them, so a flat pad may not touch.
  5. **Which way round.** On v0.2, RADIO goes to the radio island and POWER to the power island. On v0.1, with the gold contacts facing you, the two outer contacts (SWDIO and SWDCLK) sit nearest the **small power island**. The **big radio island, with the optical sensor,** goes on the other end. Both ends have ten pads in almost the same places, so the flex also fits turned end for end, and then it puts 5 V on the radio island's GND.
  6. Lay the flex on, align it under the microscope and tape it with Kapton. Touch each land with a fine tip (about 0.4 mm) at 320 °C and a little solder for 1–2 s, GND lands about 3 s. Hold the flex down until the solder sets. Two opposite corners first. Three tries on a pad at most.
     - Prove one joint before you do all 20: VSYS at the radio end to C30 +, under 1 Ω.
     - **No hot air:** part bodies are 0.21–0.33 mm from the landings and the MAXM86161 is 0.55 mm from the radio landing.
     - This method is worked out from the board files and **has not been proven on a pod yet**.
- **Connection map:** [every pad on both islands and the flex line that joins them](images/flashing/connection_map.png).
- **Software first:** the radio island can be flashed and seen on a phone by itself, before any flex ([how](getting-started-nordic.md#quick-start-the-radio-island-on-its-own)).
- **Bench pod without a flex (fallback, not tried yet):** six enamelled wires, about 0.1 mm, between the islands: VSYS, GND, SDA, SCL, CHG_PG and IMU_INT1. Then VIN to the supply and SWDIO (JR9) and SWDCLK (JR10) to the flasher. It won't fit the shell.

  ![Islands joined with six wires](images/flashing/join_with_wires.png)

- **Check, before any power:**
  - **Direction first:** flex VIN contact to C50 + must be under 1 Ω. If flex VIN reads under 1 Ω to C30 GND instead, the flex is turned end for end: don't power it.
  - Continuity on every jumper net.
  - No short from VSYS or SWDIO to GND at the power end.
  - No short between the two pad columns (gap 0.10 mm power, 0.15 mm radio). JP3–JP8 is VIN beside I2C_SCL, and JP2–JP7 and JR2–JR7 are VSYS beside I2C_SDA: a bridge there puts 5 V or 4.5 V on the 1.8 V bus.
  - A pull test on scrap: peel ≥ 3 N per landing [EST].
  - No solder may reach the bend zones; they start 0.47 / 0.51 mm past the stiffener ends.
- **Bend:** form the two S-bends over a 0.4 mm radius pin only after the joints are done. Never crease a bend.

## 4. Pod: bring-up before the cell (bench harness)

1. Before power, measure resistance to GND from VIN, VSYS, VDD_1V8 and VDD_IMU. Each should read > 1 kΩ.
   Also check that TP1 (the chip's reset pin) does not beep to GND or to SWDIO.
   The rails have no test pads: probe the capacitors listed under [Probe points](flashing-and-test.md#probe-points).
2. **Connect** VIN, GND, SWDIO and SWDCLK at the flex's gold contacts: thin wires on a bench-only pod, the spring-pin jig for any other ([flashing-and-test.md](flashing-and-test.md)).
   - **Supply:** VIN = 5 V with a 50 mA limit. Both islands must be on the flex: VIN feeds the power island, which feeds the radio.
   - **Probe:** 1.8 V only. The [Nordic dongle](getting-started-nordic.md), or a J-Link with VTref fed from 1.8 V. Never a fixed 3.3 V probe.
3. **Rails, before the probe is connected to USB:** VIN current under 20 mA with no cell, VSYS 4.5 V (C30) and VDD_1V8 1.80 V (C8).
4. **Flash:** `./flash.sh check`, then `./flash.sh pod` from `firmware/flasher/`; with a J-Link, the commands in [flashing and test](flashing-and-test.md#programming-the-nrf52832).
5. **RTT check** (needs a J-Link and the debug build):
   - the three I2C parts answer: IMU 0x6A, MAXM86161 0x62 and PART_ID, BQ21061 0x6B while VIN is present;
   - TH1 and TH4 read near room temperature.
6. **RF:** a conducted check through a pigtail at the pi-match pads, then RSSI from a phone ("Atrium" advertising). Tune the 3.3 nH / 1.0 pF match on the VNA (O-13).

**Debug kit:** the Nordic dongle for flashing, a J-Link for RTT logs, a Nordic PPK2 for current profiles (compare with the power budget in `hardware/simulation/`, 189 µA typical), nRF Connect on a phone, a microscope and a hot-air station (not for the flex).

| Symptom | Likely cause | Check |
|---|---|---|
| No SWD connection | No 1.8 V, SWDIO and SWDCLK swapped, an open flex joint at the radio end, or a locked chip | 1.80 V at C8; the joints again; then erase the chip (`flash.sh pod`, or `nrfutil device recover`) |
| VIN current > 50 mA | Short at a WLCSP / DSBGA ball or a 0201 | Thermal camera or IPA-evaporation spot; X-ray |
| I2C device missing | Ball joint open, or its rail missing | VDD_IMU at C60, VSYS at C51; the X-ray of U10 / U13 |
| BLE range poor | Match off, or a coated shell detuning | VNA S11 bare vs coated shell (O-13, O-36) |
| PPG flat or saturated | Window film left on, gasket gap, LED rail low | Remove film; check VLED headroom (O-16) |

## 5. Pod: fitting the cell (the risky joint)

A 1-D fin model of the cell lead, from the joint to the pouch seal, gives:

| Lead | Joint to seal | Bare: peak at 1 s / 3 s | Max dwell for ≤ 80 °C | With a copper clip on the tab |
|---|---|---|---|---|
| Ni tab 3 × 0.08 mm (pod) | 2.5 mm | 116 / 188 °C | 0.4 s (3 s if heat spreads into the stack) | > 8 s |
| Cu wire 28 AWG (case) | 5 mm | 48 / 77 °C | 3.2 s | > 8 s |

The model is pessimistic: the joint is held at 250 °C and the seal's heat capacity is small. Even so, the pod cell can't take a normal 2–3 s hand joint. Procedure:
1. Order cells with the tabs spot-welded by the maker, ideally with a nickel extension tab, so the joint sits 5 mm or more from the seal. Confirm tab width, length and position on the Sharvi drawing (O-26).
2. Fit the cell last, after every reflow, cleaning and test step. The bring-up in section 4 runs without it.
3. Pre-tin the island pads (CELL+ / CELL−, 1.0 × 1.2 mm) and the tab ends, with flux.
4. Clip flat copper tweezers or a crocodile clip on the tab between the joint and the seal.
5. One touch, 1 s or less, fine tip at 330 °C. Let it cool before any second touch. Never touch the seal.
6. Kapton over each joint. Fold the tabs as the bay drawing shows. Nothing rigid may press on the pouch.
7. Check: cell voltage at BT1 to BT2 (BT2 is not GND). The pod stays off until 5 V reaches VIN: the charger starts in ship mode. With 5 V on VIN, CHG_PG goes low, and the charge current is about 15 mA once the firmware sets ICHG. Charge the first pods on [two pogo pins](pogo-charging.md).

**Swell:** the bay leaves 0.165 mm above the measured 4.1 mm cell. Measure 10 cells before freezing the shell (O-11), and cycle 300 times (O-21). Hold the cell with the bay, not glue. If a tape is needed, use thin PET double-coated PSA and only where the z-stack has room [VERIFY against the stack].

## 6. Pod: mechanical assembly

From [mechanical.md](mechanical.md):
1. Base inner side up in a soft nest. Apply the 0.03 mm flex-to-base transfer tape (e.g. Nitto No.5603) on the flex footprint, with the five contact holes and the four pins cut out.
2. Lay the islands-and-flex assembly in (the flex arrives with JLC's steel stiffener bonded on): the islands sit on the base posts, the four pins pass through holes H1–H4 in flex and steel, each contact pad centred in its hole.
3. A drop of UV acrylic or epoxy in each pin hole, then cure. Push test: 2 N on each contact pad from below must not lift the pad.
4. Window gasket (black LSR, or cut black silicone for EVT) round the MAXM86161, flush with the bed floor; thermal gel on the TH1 boss: fill the 0.19 mm gap (raise the boss 0.09 mm once the real TH1 height is confirmed).
5. Cell: 0.065 mm double-coated tape on the stiffener (Nitto No.5606, 0.06 mm, is close enough), then the cell (9.1 mm along the pod, tabs to the power island); fold the tabs onto CELL+ / CELL−. Then the shell over the top: its ribs clamp the islands' top bands.
6. **Perimeter bond (the sweat seal):** medical UV-cure adhesive [VERIFY grade] run all round the base joint, then UV cure. For EVT a thin bead of skin-safe epoxy works.
7. **Leak check:** submerge 10 min at 0.5 m with a dye wipe, or use a pressure-decay fixture [EST]. Then a final electrical test in the jig.

**Why not ultrasonic welding for EVT:** it is the fast production joint for medical wearables, but vibration at 21 × 11 mm risks the cell and the WLCSP joints. Keep adhesive for EVT and trial welding later on dummy builds.

## 7. Finish (pod shell)

Covered in full in [mechanical.md](mechanical.md#form):
- **Satin metallic silver that stays non-conductive** (the antenna is 0.3 mm behind the wall).
- **EVT:** SLA at 25 µm layers, sanded 400 → 800 → 1500, fine bead-blast, filler primer, mica or pearl silver (no aluminium flake), matte 2K clear. An NCVM shop can also coat SLA parts.
- **Production:** textured PC moulding, NCVM and a matte UV hardcoat.
- **Before choosing the coating:** measure S11 and efficiency with a bare shell and a coated shell (O-36).
- **Skin contact:** the base stays uncoated. Mask the rim, or get ISO 10993-5/-10 data for the hardcoat (O-37).

## 8. Skin adhesive

- **Early prototypes:** pimple patches, with a hole over the sensor window: [how](mechanical.md#early-prototypes-pimple-patches). The rest
  of this section is the production pad.

- **Pad:** the disposable 0.10 mm double-coated medical pad in the base bed (the optical module stands 0.05 mm proud of its face), six to a card. Medical acrylic on the pod side; on the skin side, a high-tack acrylic or a silicone.
- **Supplier:** not chosen. Start with Solventum (3M's former healthcare business) and compare at least one other medical-tape maker.
- **Candidates [VERIFY thickness: 0.10 mm in total]:** Solventum 1577 and 2477P. For longer wear, compare a 4075 / 4076-class tape (14-day rated).
- **Change interval:** every charge, when an edge lifts, or after 2 days. That sits inside the 3-day rating of the shorter-wear tapes and the pod's roughly 4-day battery.
- **EVT cutting:** kiss-cut the die-line (`mechanical/pod/DXF/skin_pad_dieline.dxf`) on a vinyl cutter or a CO₂ laser.
- **Production:** an ISO 13485 medical converter, with ISO 10993-5/-10 data.
- **Wear test (O-19):** 10 people, 8 h+ per day, desk day, run, shower, side-sleep. Record lift-off, residue and skin redness. Compare acrylic against silicone skin sides.
- **Peel matters more than load:** about 0.3 N at 10 g of acceleration on 130 mm² is only about 2 kPa. If edges lift, add the optional 1.0–1.5 mm clear PU skirt.

## 9. Charging case

1. **PCBA (JLC, one side, 0.10 mm foil):** CH32V003, BQ24040 (WSON-10, thermal pad), TPS61023, SY6280, translators, LDO, LEDs and button. D1 / D2 are 1N5819WS SOD-323 (C191023). In a pogo short the SY6280 limits at 0.34–0.57 A and the conducting diode dissipates 236–329 mW against a 200–250 mW rating, so firmware must cut VIN_EN within 50 ms of the 80 mA trip (B-8).
2. **Meter check, no power:** resistance to GND (TP3), black lead on GND. Let each reading settle. None may be a short.

   | Net | Where | Good |
   |---|---|---|
   | VDD (the cell's + rail) | TP2 | above 1 kΩ |
   | VBUS (USB 5 V) | C1 | about 4 kΩ or more: R3 + R4 are 4.4 kΩ |
   | Boost output | C4 | above 1 kΩ |
   | 5V_POD | C5 | above 1 kΩ |
   | POGO_VIN | C6 | above 1 kΩ |
   | 1.8 V for the level shifters | C10 | above 1 kΩ |
3. **Flash (before the cell):** WCH-LinkE on TP1 SWIO / TP3 GND, with TP2 at 3.3 V from the programmer. Firmware source is in `firmware/case/`.
   - Run `minichlink -w atrium_case.bin flash -b`.
   - Write the option byte USER = 0xDE once per board ([`firmware/case/README.md`](../firmware/case/README.md)): hardware watchdog, and PD7 as a GPIO (blue LED). Never run `minichlink -D`: it turns the watchdog back to software mode.
   - With a cell fitted, connect only SWIO and GND; don't back-feed VDD.
   - The MCU answers SWIO for 5 s after reset and whenever USB is in.
4. **Bring-up on USB (current-limited 5 V, 500 mA; start at 100 mA with no cell):**
   - VBUS_DET seen.
   - Charge current set by R5 2.7 kΩ on ISET: expect about 200 mA (187–210 mA).
   - Cell temperature cut-off: warm TH2 (hot air, about 50 °C) and cool it (freeze spray) and check that the charge current reduces and stops, and comes back when TH2 returns to room temperature (B-10).
   - The BQ24040 drops about 0.3 W at the start of constant current; thermocouple on U2.
   - Boost 5.2 V with BOOST_EN.
   - SY6280 limits at about 0.45 A into a short.
   - Pogo VIN switches with VIN_EN.
   - With a golden pod docked: the case reads presence through SWDIO and does a hard reset through CTRL-AP.
5. **Cell:** KP-502030 with nickel tabs off its protection board (owner 2026-11-17; check: PCM present, tab width, thickness and length past the PCM, exit position).
   - Leads up through the two plated 0.8 mm holes, past the cell end, soldered on top: red to BT1 (+), black to BT2 (−).
   - Pre-tin. 2–3 s per joint is within the simulated limit at 5 mm.
   - Small slack loop, a glue dot for strain relief, foam pad under the cell.
6. **Mechanical** (`mechanical/case/`):
   - **Tub:** cell on foam, PCB onto its ledges.
   - **Pogo pins:** hand-solder P1–P4 on their Ø1.4 mm pads before the deck goes on. The part is not chosen yet (O-40).
   - **Deck:** two magnets, the four pogo collars, PCB clamp posts.
   - **Lid:** barrel hinge, snap detent, hold-down foam, lid magnet over the hall sensor.
   - Light pipe over D3 (0.41 mm air gap) and the recessed button cap.
7. **End-of-line test:**
   - LED patterns.
   - Button: short press, 5 s and 12 s holds.
   - Lid sensor.
   - Charge a flat pod.
   - Boost efficiency at 100 mA.
   - Standby current under 50 µA [EST; measure].

## 10. End-of-line tests

| Pod step | Check | Limit |
|---|---|---|
| 1 | VIN current, no cell | < 20 mA |
| 2 | Flash and verify | Pass |
| 3 | I2C IDs (IMU, MAXM86161 PART_ID, BQ21061 STAT0) | Pass |
| 4 | TH1, TH4 vs ambient | ±1.0 °C |
| 5 | Charge current at the 15 mA setting | 13–17 mA |
| 6 | RSSI at 1 m vs a golden pod | Within 4 dB |
| 7 | PPG: LED drive and photodiode counts on a grey reference target in the jig lid | Within ±20 % of golden [EST] |
| 8 | Ship mode, then wake on VIN | Pass |
| 9 | After sealing: leak check, then steps 1, 3 and 6 again | Pass |

There is no published factory procedure for PPG. A fixed grey target (or a simple optical simulator) in the jig lid is enough for EVT; a pulsing target can come later.

## 11. Tools and consumables for the first 10 pods and 5 cases

- **Hand tools:** fine-tip iron (0.2 mm conical, 1.2 mm chisel) with a 330 °C setting; hot-air station with a 3 mm nozzle; stereo microscope (10–40×); flat copper clip tweezers.
- **Consumables:** tacky flux (no-clean), 0.3 mm SAC305 wire, Kapton tape, IPA.
- **Programmers and meters:** Nordic nRF52840 Dongle for the pod; J-Link for RTT logs and production; WCH-LinkE for the case only; bench supply with a current limit; Nordic PPK2; a 0.1 mm thermocouple for the dummy-cell soldering trial; USB-C power meter.
- **Jigs:** pod programming jig (`mechanical/programming-jig/`), which also [charges the first pods](pogo-charging.md), with spring pins of 0.3 N or less and a hold-down lid; [flex holder](../mechanical/README.md#flex-holder) for joining the islands; printed shell nest.
- **Adhesives:** medical UV adhesive and lamp; thermal gel; the skin tape for the pads.

## 12. Open items

| # | Item | Close with |
|---|---|---|
| B-1 | Closed 2026-11-09: U1 0.21, U10 0.22, U2 / U13 0.20, U12 EP 0.38 in the production paste Gerbers. U12 checked 2026-11-11 against the AP6683 package drawing (page 11): leads 0.25 × 0.25 mm at the corners on a 0.65 mm pitch, diamond exposed pad 0.48 mm; the board has the same pitch, positions and exposed pad, with 0.40 × 0.20 mm lead pads (80 % of the lead width, 0.175 mm toe). Check the U12 joints on the first panel's AOI; for DVT, widen the lead pads to 0.25 mm | – |
| B-2 | Closed 2026-12: JLC placed the WLCSP 0.4, the DSBGA 0.35 and 0201 parts on both sides of the HDI islands, and X-rayed the first panel. Every ball is present; gaps hidden behind other parts are settled with the meter (section 4) | Resistance checks on the first pods |
| B-3 | Pod cell order spec (O-26): 400909, measured 9.1 × 8.8 × 4.1 mm (2026-11-17), at most 9.2 × 9.2 × 4.2 mm, two nickel tabs 4.6 mm apart and centred on the 8.8 mm edge, positive on the BT1 side, tab length enough to fold down onto the power island (welded extension wanted); ask the supplier for a drawing with the order. Case cell: leads and PCM | Supplier drawing / samples Incoming: measure every cell; > 4.2 mm thick is a reject (O-55). |
| B-4 | Dummy-cell soldering trial with a thermocouple at the seal | Bench, before the first pod |
| B-5 | Perimeter UV adhesive grade (skin-safe) and leak-test method | Supplier data, bench |
| B-6 | MSL and protective film on the MAXM86161; reflow bake | ADI data sheet |
| B-7 | Flex joints: prove the opened-film method of section 3 (soldering through the closed film did not join), and measure the landing's peel strength (O-60) | Scrap flex |
| B-8 | 1N5819WS overload in a pogo short (236–329 mW vs 200–250 mW rated) | Firmware trip ≤ 50 ms: a per-frame check armed from 10 ms after each VIN-on edge, the signature and soft-reset pulses included. Worst cases, host-tested in `firmware/case`: a short present at the edge is cut within 50 ms of it (10 ms + 2 frames), a later short within 40 ms. If the MCU hangs, the 100 ms hardware watchdog (option byte USER 0xDE) resets it, PD0 floats and R10 turns the SY6280 off; after a watchdog reset the feed waits 30 s. Still to be measured with an oscilloscope on a shorted dock (POGO_VIN to GND through 1 Ω, VIN_EN within 50 ms) and with the hang-test image (`case.sh hang-test`, U4.EN within about 100 ms), with the inrush after a VIN-on edge (expected under 2 ms; the 10 µF C50 at the 0.34 A limit charges in 0.15 ms). Inside the 10 ms blanking only the SY6280 limit applies |
| B-9 | Closed 2026-12-08: every polarised part was checked on JLC's placement pictures against the Gerbers. JLC's engineer had to turn U2, U3, U11, U13 and D10 from the CPL angles, and D10 came back reversed once; all were right before production. Repeat this check on every order: JLC's library angles are not the PCB tool's | – |
| B-10 | BQ24040: cell-temperature cut-off works, and U2 heat at 200 mA. TH2 sits on the board 3.0 mm from U2, the closest free spot to the charger's TS pin; it may read the charger's own heat (estimate 2–3 °C). Check TH2 against a thermocouple on the cell while charging | First case bring-up (hot air and freeze spray on TH2, thermocouples on U2 and the cell) |
