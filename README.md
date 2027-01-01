<p align="center">
  <img src="docs/images/renders/hero_silver.jpg" alt="The Atrium pod in metallic silver" width="100%">
  <br><sub>The pod, rendered from the part files. The first circuit boards are made; no complete pod is built yet.</sub>
</p>

<p align="center">
  <img src="docs/images/atrium-mark.svg" alt="Atrium mark" width="88">
</p>

<h1 align="center">Atrium</h1>

<p align="center">
  <b>An open optical wearable, small enough to forget.</b><br>
  Designed in Ahmedabad by <a href="https://localforge.in">Local Forge</a>.
</p>

<p align="center">
  <a href="https://certification.oshwa.org/in000108.html"><img src="docs/images/oshw-certification-mark-IN000108.svg" alt="OSHW certification mark, UID IN000108" width="180"></a>
</p>

<p align="center">
  <a href="docs/quick-start.md">Quick start</a> ·
  <a href="docs/getting-started-nordic.md">Flash a pod</a> ·
  <a href="#status">Status</a> ·
  <a href="#see-it-go-together">See it move</a> ·
  <a href="#how-it-sticks-on">How it sticks on</a> ·
  <a href="#the-story">Story</a> ·
  <a href="#inside">Inside</a> ·
  <a href="#talking-through-bone">Bone conduction</a> ·
  <a href="#what-it-costs-to-make">Cost</a> ·
  <a href="#whats-next">What's next</a> ·
  <a href="#at-a-glance">At a glance</a> ·
  <a href="#get-the-app">Get the app</a> ·
  <a href="#whats-in-this-repository">Repository</a> ·
  <a href="CONTRIBUTING.md">Contribute</a> ·
  <a href="#licence">Licence</a>
</p>

---

Atrium is a small pod that sticks to the side of your head, just behind the eye. It's about two centimetres long. It shines
light into the skin, feels how you move, and works out your pulse, heart-rate variability, sleep, activity and how your
skin temperature drifts. It keeps the log itself and passes it to your phone over Bluetooth. No account. No cloud.

Everything we use to make it is in this repository: the circuits, the boards, the enclosure, the firmware, the app, and the
simulations behind our decisions. Build one, change it, or just look around and see how it's done.

It isn't finished. This is what building it looks like.

## Status

**1 January 2027.** The first circuit boards are here, and they're on the bench. JLCPCB made and
assembled them. So far the only thing we've done by hand is connect the flex, the thin strip that joins a pod's two boards.

<p align="center">
  <img src="docs/images/photos/first_panel_2027-01-01.jpg" alt="An assembled Atrium panel held in a hand: two power islands and two radio islands" width="60%">
  <br><sub>A real panel: the boards for two pods. Each pod takes one small board (top) and one bigger one (below).</sub>
</p>

Our first pod didn't work. We connected the flex back to front. Its two ends look
almost the same and nothing on it said which was which. That one is on us, so the next flex has its ends marked. The next
pod goes together [the right way round](docs/build-assembly-test.md#3-pod-flex-to-islands).

So, plainly: **there is no working pod yet.**

| | Where it stands |
|---|---|
| **Pod boards** | Made, assembled and X-rayed by JLCPCB. In our hands |
| **First pod** | Boards ready; the flex gets connected next, the right way round. Then [meter checks, first power and first flash](docs/getting-started-nordic.md) |
| **Charging the first pods** | [Two spring pins in a printed jig](docs/pogo-charging.md). Not tried yet |
| **Charging-case board** | Made, not powered yet. Its spring pins [still have to be chosen](docs/open-items.md) (O-40) |
| **Enclosure** | Designed, and every moving part [checked for clashes](mechanical/README.md#see-it-move) in CAD. Files for a home 3D printer included |
| **Skin adhesive** | [Pimple patches](#how-it-sticks-on) for the early prototypes, a medical adhesive later |
| **Firmware** | Pod 0.2.0 and case 0.1.2. Tests pass and it runs in two chip simulators, but not on a real pod yet |
| **App** | Android and iOS, v0.2.0. Try it today with sample data |

What's still open is in [`docs/open-items.md`](docs/open-items.md). We keep that list honest.

## See it go together

<p align="center">
  <img src="docs/images/motion/assembly_motion.gif" alt="Animation: the pod is built up from base, flex, boards, cell and shell, while other pods drop into the programming jig, onto the desk charger and into the charging case as its lid opens and closes" width="100%">
  <br><sub>From the real part files: a pod being built, the programming jig, the desk charger (the Plinth) and the charging case.
  You can <a href="mechanical/README.md#see-it-move">turn it around in 3D</a> too.</sub>
</p>

<p align="center">
  <img src="docs/images/plates/pod_exploded_infographic.jpg" alt="Exploded view of the pod with each part labelled: shell, chip antenna, nRF52832, radio island, power island, cell, flex, stiffener, base and optical window" width="100%">
</p>

<p align="center">
  <img src="docs/images/renders/pod_studio_dimensions.png" alt="Studio render of the pod with its dimensions: 20.9 by 11.0 by 5.45 mm" width="100%">
</p>

We also made a short film. It's from November 2026, so the app and the flex have changed since.

https://github.com/user-attachments/assets/29e595bc-7b6f-4664-8e52-f603c6576f4c

<p align="center"><sub><a href="docs/images/video/atrium_assembly_film_1080p.mp4">Download the film</a> (57 s, MP4)</sub></p>

## How it sticks on

Right now, with pimple patches. Yes, the ones from the pharmacy. They're made for skin, they're cheap, and you can buy
them anywhere, which is all an early prototype needs.

They won't be in the finished product. A pimple patch is made for a few hours, not for days of sweat, sleep and showers.
For production we want a proper skin-friendly medical adhesive from a company that specialises in them, such as Solventum
(3M's former healthcare business) or someone like them. We haven't picked one yet. These tapes already exist for
wearables, so it's a matter of choosing and testing rather than inventing.

If you're trying this at home, one thing matters: **cut a hole in the patch over the sensor window.** Light leaks sideways
through a clear patch and spoils the reading. The rest is in the
[skin pad notes](docs/mechanical.md#early-prototypes-pimple-patches).

## Quick start

| I want to | Start here |
|---|---|
| Try the app, no pod needed | Install the demo APK from [Releases](https://github.com/Het-Bhavsar/Atrium/releases/latest) |
| Look at the design | Schematic and board PDFs in `hardware/`, drawings in `mechanical/` |
| Print the parts | [Which file to print](mechanical/README.md#which-file-to-print) |
| Build the firmware | `firmware/tests/fw.sh image`, then `test` and `build`. You only need Docker |
| Flash a pod with a Nordic dongle | [`docs/getting-started-nordic.md`](docs/getting-started-nordic.md) |
| Charge a first pod | [`docs/pogo-charging.md`](docs/pogo-charging.md) |
| Order, build and pair pods | [`docs/quick-start.md`](docs/quick-start.md) |

## The story

In a Roman house, the atrium was the open hall in the middle, with the sky for a roof. Light came in there and people met
there. Your heart has one too: the chamber where blood arrives before every beat.

I named this after both. It reads your pulse with light, and it's open.

It began as a 28 × 14 mm board, which was far too big to forget on your head. So I moved the optics into one module, went down
to a 30 mAh cell, and split the electronics into two tiny boards that sit in the rounded ends of the pod, with the
battery between them. Plenty of ideas didn't survive. They're all still here, with the reasons, in
[`docs/story.md`](docs/story.md) and [`legacy/`](legacy/).

<p align="center">
  <img src="docs/images/plates/pod_placement.jpg" alt="Line drawing of a head from the side: the pod upright in the temporal hollow, beside the eye" width="100%">
  <br><sub>You wear it upright in the temporal hollow, about a thumb-width behind the eye.</sub>
</p>

## Inside

Every track on these boards was routed by hand. No autorouter.

<p align="center">
  <img src="docs/images/plates/boards.jpg" alt="The two pod boards joined by the flex" width="100%">
</p>

<p align="center">
  <img src="docs/images/plates/layout_islands.jpg" alt="Radio and power island layouts, top and bottom" width="100%">
</p>

<p align="center">
  <img src="docs/images/plates/layout_flex.jpg" alt="Flex jumper layout, top and bottom" width="100%">
</p>

<p align="center">
  <img src="hardware/pod/islands-panel/Pod_Islands_Panel_render.png" alt="The islands panel: 20 pods on one 6-layer panel" width="100%">
  <br><sub>The big panel makes 20 pods in one order. We made our first boards on a small one, two pods at a time.</sub>
</p>

A pocket case charges the pod. A desk charger, the Plinth, comes in a later build.

<p align="center">
  <img src="docs/images/plates/case.jpg" alt="Charging case, open, with the pod in its nest" width="100%">
</p>

<p align="center">
  <img src="docs/images/plates/layout_case.jpg" alt="Charging case board layout, top" width="100%">
</p>

## What's next

First we get a pod working and put it on real heads. After that, these are the things I most want to do.

**Make it smaller.** It's 20.9 mm long because we use an off-the-shelf battery. With a custom-shaped one, and the charging
contacts turned sideways, about 18 mm looks possible with the same battery life. I've wanted 17 mm from the start, but
that costs some battery. The sums are in [`docs/research/next-pod.md`](docs/research/next-pod.md).

### Talking through bone

When you speak, your skull vibrates, and the pod sits right on it. So a later version could let you tap the pod and talk to an
AI assistant with no microphone, and maybe one day hear the answer through the bone with nothing in your ear.

It doesn't do that yet. The motion chip on today's board can feel your voice, and the firmware can record it for research. Turning
that into words needs speech recognition trained on bone sound, and an answer you can hear needs a part that isn't on the board.

I've put everything we learned in one place, so you don't have to start from zero: how it works, what the studies found, what our
simulation says, open datasets and what the next board needs. Start with
[`docs/research/bone-conduction.md`](docs/research/bone-conduction.md).

### Can it see blood flow in the brain?

People always ask. **No, it can't. And neither can any other sensor whose light and detector sit this close together.** I
wanted it to, so I checked before saying anything.

<p align="center">
  <img src="docs/images/research/light_depth_explainer.jpg" alt="How deep light travels at 2 mm and at 30 mm spacing" width="100%">
</p>

How deep light goes before it comes back depends on how far apart the light and the detector are. Ours are about 2 mm
apart. In our simulations the green light never leaves the scalp, and in red and infrared the brain makes up **0.1 % of the
pulse at most**. What you're really seeing is the artery that feeds the scalp.

We tried a second detector 18.5 mm away. The brain's share went up to about 1 %, and the jaw muscle's to about three
quarters, so we dropped it. Proper brain-sensing research puts them about **3 cm** apart, and even then the brain is only
about 10 % of the signal. Cleverer software doesn't close that gap.

So when a small device claims to read brain blood flow, ask how far apart its light and detector are, and what it was
tested against. The full reasoning is in [`docs/brain-blood-flow.md`](docs/brain-blood-flow.md), and the study with all its
data is in [`docs/research/brain-blood-flow/`](docs/research/brain-blood-flow/README.md).

If any of this is the part you'd like to build, have a look at the [roadmap](docs/roadmap.md) and open an issue. I'd love the help.

— Het

## What it costs to make

For 1,000 sets, each with a pod, a charging case, ten changeable skin pads (5 pairs) and a box. This is for the smaller pod we'd like to
make in bulk, with a custom-shaped battery. It isn't designed yet:

| | Per set |
|---|---:|
| Pod and skin pads, materials | $27.25 |
| Charging case, materials | $6.05 |
| Box and cable | $1.50 |
| Factory charge, 15 % | $5.22 |
| **Total** | **$40.02** (about ₹3,802) |

That covers the electronics, battery, plastic casing, silver plating, adhesives and box. The electronics are real prices from
1 January 2027; the battery, casing, plating, adhesives and box are our estimates. Moulds are a one-time capital cost, so they aren't in here.
Freight, tax and certification are extra too. It's a making cost, not a selling price. Every line, and the same
sum for today's pod, is in [`docs/cost.md`](docs/cost.md).

## At a glance

| | |
|---|---|
| **Pod** | 20.9 × 11 × 5.45 mm, rounded ends, flat top, satin metallic silver (NCVM on PC, non-conductive for the antenna) |
| **Boards** | Two rigid 6-layer HDI islands, 0.82 mm (1+4+1, laser microvias, filled via-in-pad), joined by a 2-layer polyimide flex under the cell |
| **Radio** | Bluetooth LE, nRF52832 WLCSP; KH-1608 chip antenna at the tip, 50 Ω coplanar feed with arc bends, copper-free on every layer under the antenna |
| **Optics** | MAXM86161A module (green, red and infrared LEDs, photodiode, front end) behind a pill window. The first boards carry its predecessor, the MAXM86161, because the newer part was out of stock |
| **Other sensors** | LSM6DSV16BX motion, a skin NTC and a top NTC |
| **Power** | 30 mAh Li-po (9 × 9 × 4 mm), BQ21061 charger, AP6683 protection, 1.8 V rails; about 4 days in the default mode (to be measured on EVT units) |
| **Charging** | ENIG contacts on the skin side: VIN at the centre and ground either side, so it charges either way round, plus two SWD contacts for programming and for the charging case. The first pods charge on two [pogo pins in a simple fixture](docs/pogo-charging.md); in the case, two snap clips hold the pod on its pins |
| **Case** | 2-layer board: CH32V003 MCU, BQ24040 charger with cell-temperature cut-off, 5 V boost and current limit into the pod; about 8 pod charges per case charge (estimated) |
| **Wear** | Upright, window end up. A hidden 0.10 mm disposable pad under the pod; nothing shows. Early prototypes use [pimple patches](#how-it-sticks-on) |
| **Build** | Parts from the LCSC / JLCPCB catalogue; both islands on one panel for one PCBA order |
| **Software** | Pod firmware on Zephyr RTOS with MCUboot, case firmware for the CH32V003, Flutter app for Android and iOS. No account and no cloud: data stays on the phone, unless you host the optional [agent connector](app/agent-connector/README.md) yourself |


## Get the app

<p align="center">
  <img src="docs/images/app/app_daily.jpg" alt="App screens: Welcome, Today, Heart, Sleep, Trends" width="100%">
</p>

<p align="center">
  <img src="docs/images/app/app_setup.jpg" alt="Setup screens: pairing, placement, signal check, device and skin pad" width="100%">
  <br><sub>Screens from the demo build, with sample data.</sub>
</p>


The Android app is on the [Releases page](https://github.com/Het-Bhavsar/Atrium/releases/latest):

- `atrium-…-demo-arm64-v8a.apk`: sample data, no pod needed. Start here.
- `atrium-…-pod-arm64-v8a.apk`: talks to a real pod over Bluetooth.
- `armeabi-v7a` builds for older phones.

The iOS app builds from `app/android-ios` with Flutter (see its README).

## What's in this repository

```
hardware/
  pod/radio-island/      schematic (PDF; SVG and SchDoc per page) · pcb (PcbDoc, PDF, STEP, renders) · production (Gerbers, BOM, CPL, IPC netlist)
  pod/power-island/      same
  pod/flex-jumper/       same
  pod/islands-panel/     the 4 × 5 panel of both islands: PcbDoc, Gerbers, BOM, CPL, order notes
  pod/islands-panel-1x2/ the small panel the first boards were made on: 2 pods
  case/charging-case/    same as the islands
  design-data/           netlist, pin map, PCB and flex rules, board outlines (DXF)
  simulation/            reports: RF chain, impedance, link budget, optics, power, charging, thermal, assembly
  stencil-report.md      stencil area ratios for every board
  easyeda/               the native EasyEDA Pro project: every board, editable
mechanical/
  pod/ case/ plinth/ programming-jig/ packaging/    drawings (PDF) · STEP · STL · GLB · DXF
  renders/                                          product and section renders
firmware/                pod (Zephyr) and case (CH32V003) firmware with tests
  flasher/               turns a Nordic nRF52840 Dongle into the pod's programmer
app/android-ios/         Flutter app for Android and iOS
app/agent-connector/     optional connector for AI agents, to host yourself
docs/                    getting started, architecture, mechanical, charging case, build and test, features, BLE GATT, story
legacy/                  earlier revisions and concepts, with why each was dropped
```

The `.SchDoc` and `.PcbDoc` files are Altium format, exported from EasyEDA Pro, and open in Altium Designer and in KiCad
(File → Import). The PDFs and Gerbers need no EDA tool.

## Contributing

Come and help. Firmware, the app, signal processing, mechanical design, testing on real heads, fixing our English: all of it
counts. Start with [`CONTRIBUTING.md`](CONTRIBUTING.md) and the [roadmap](docs/roadmap.md).

## Not a medical device

Atrium is for wellness and research. It doesn't diagnose, treat or prevent anything. Please don't make medical decisions
from its readings.

## Licence

Copyright 2026 Het Bhavsar. Atrium is published through [Local Forge](https://localforge.in), an open-source
community that enables made-in-India hardware development. Source location:
<https://github.com/Het-Bhavsar/Atrium>.

| Folder | What it covers | Licence | SPDX |
|---|---|---|---|
| `hardware/`, `mechanical/` | Schematics, layout, the EasyEDA Pro project, production files, CAD, drawings, simulations | [CERN Open Hardware Licence v2, Strongly Reciprocal](LICENSE) | `CERN-OHL-S-2.0` |
| `firmware/` | Pod and case firmware | [Apache License 2.0](firmware/LICENSE) | `Apache-2.0` |
| `app/` | Phone app | [Apache License 2.0](app/LICENSE) | `Apache-2.0` |
| `docs/`, `README.md` and the other Markdown files | Documentation, images, renders, photographs and research data | [Creative Commons Attribution-ShareAlike 4.0](docs/LICENSE) | `CC-BY-SA-4.0` |
| `legacy/` | Earlier revisions: design files under `CERN-OHL-S-2.0`, text and images under `CC-BY-SA-4.0` | [legacy/LICENSE.md](legacy/LICENSE.md) | both |

- **Hardware.** CERN-OHL-S-2.0 is strongly reciprocal: if you make and convey a product from these files, or a modified
  version of them, you must make the complete source of your version available under the same licence, keep the
  copyright and licence notices, and keep or add a source location that points to it.
- **Software.** Apache-2.0 allows use, change and redistribution, including commercial, with a patent grant. Keep the
  licence and copyright notices and mark the files you change.
- **Documents.** CC BY-SA 4.0 requires credit ("Atrium by Het Bhavsar / Local Forge", with a link to the source location), a link to
  the licence, a note of changes, and the same licence on adaptations.
- **Names and marks.** The licences cover the design, code and text. They do not grant rights to the names "Atrium" and
  "Local Forge" or their logos. A product built from these files must not suggest that Local Forge made or endorses it.
- **Selling it.** The licences let anyone make, change and sell Atrium without asking first. What they may not do is
  close it or borrow its name: whoever sells hardware made from these files must publish the complete source of their
  version (including their changes) under CERN-OHL-S-2.0, keep every copyright, licence and source-location notice,
  credit the documentation, and must not use the names Atrium or Local Forge, their logos or an OSHWA certification
  that is not theirs. Someone who breaks these terms loses the licence. The seller, not the designer, is responsible
  for the safety and regulatory approval of what they sell.
- **Third-party material.** Libraries the firmware and app build against, the app font, the datasets behind the sleep
  model and the depth study, and the component library parts keep their own licences; see
  [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- **No warranty.** Each licence disclaims all warranties and liability to the extent the law allows.

Atrium is certified open source hardware: [OSHW] IN000108 | Certified open source hardware | [oshwa.org/cert](https://certification.oshwa.org/in000108.html).
OSHWA certified version 0.1.0-evt on 14 November 2026. The certification covers the openness of the design, not its
safety or quality ([certification.md](docs/certification.md)).
