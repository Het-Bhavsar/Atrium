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
  <a href="#is-this-for-you">Is this for you?</a> ·
  <a href="#status">Where it is today</a> ·
  <a href="#see-it-go-together">See it move</a> ·
  <a href="#get-the-app">The app</a> ·
  <a href="#inside">Inside</a> ·
  <a href="#whats-next">What's next</a> ·
  <a href="#what-it-costs-to-make">Cost</a> ·
  <a href="#at-a-glance">Specs</a> ·
  <a href="CONTRIBUTING.md">Help out</a> ·
  <a href="#licence">Licence</a>
</p>

---

Atrium is a small pod you stick on the side of your head, just behind the eye. It's about as long as a fingertip. It's being built to
follow your pulse, your sleep, how much you move and how your skin temperature changes, and to show it all on your phone.

You don't need an account, and there's no cloud. What it learns about you stays on your phone unless you choose to share it.

I'm building it in the open. The circuits, the plastic parts, the code, the app, the costs and the mistakes are all here. You can
build one, change it, or take one piece of it for something of your own.

It's not finished, and there's no working pod yet. If you'd like to watch one come together, or help, you're in the right place.

## Is this for you?

| If you | Start here |
|---|---|
| are just curious | [See it go together](#see-it-go-together), then [the story](#the-story) |
| want to try the app | Install the demo from [Releases](https://github.com/Het-Bhavsar/Atrium/releases/latest). It has sample data, so you don't need a pod |
| have a 3D printer | [Which file to print](mechanical/README.md#which-file-to-print) |
| want to build a pod | [Quick start](docs/quick-start.md), then [flash it with a Nordic dongle](docs/getting-started-nordic.md) and [charge it](docs/pogo-charging.md) |
| write firmware | [`firmware/`](firmware/README.md). You only need Docker to build and test it |
| design circuit boards | Open the PDFs in [`hardware/`](hardware/README.md). You don't need any special software for those |
| make batteries, or need a tiny one | [The battery we're looking for](docs/cost/custom-cell-quote-request.md) |
| study sleep, pulse or speech | [Bone conduction](docs/research/bone-conduction.md) and [light in the head](docs/brain-blood-flow.md) |

## Status

*Where things are on 1 January 2027.*

The first circuit boards have arrived. JLCPCB made and assembled them. The one thing we've done by hand so far is connect the
flex, a thin bendy strip that joins the two boards inside a pod.

<p align="center">
  <img src="docs/images/photos/first_panel_2027-01-01.jpg" alt="An assembled Atrium panel held in a hand: two power islands and two radio islands" width="60%">
  <br><sub>A real panel: the boards for two pods. Each pod takes one small board (top) and one bigger one (below).</sub>
</p>

We got the first one wrong. The flex went on back to front, and the pod never answered. Both ends of the strip look almost the
same and nothing on it told us which was which, so we've marked them in the next version. The next pod is being put together
[the right way round](docs/build-assembly-test.md#3-pod-flex-to-islands).

| | |
|---|---|
| **The pod's boards** | Made, X-rayed and on our bench |
| **The first working pod** | Not yet. Next we connect the flex, check it with a meter, [then load the software](docs/getting-started-nordic.md) |
| **Charging it** | For now, with [two spring pins in a printed holder](docs/pogo-charging.md). We haven't tried it yet |
| **The charging case** | Its board is made but hasn't been switched on. We still have to [choose its spring pins](docs/open-items.md) (O-40) |
| **The plastic parts** | Designed, and [checked on the computer](mechanical/README.md#see-it-move) for anything that bumps. You can print them at home |
| **The pod's software** | Written and tested in simulators. It hasn't run on a real pod |
| **The app** | Works on Android and iPhone with sample data. You can [try it now](#get-the-app) |

We keep a list of [everything that's still open](docs/open-items.md), including the awkward parts.

## See it go together

<p align="center">
  <img src="docs/images/motion/assembly_motion.gif" alt="Animation: the pod is built up from base, flex, boards, cell and shell, while other pods drop into the programming jig, onto the desk charger and into the charging case as its lid opens and closes" width="100%">
  <br><sub>A pod being built, next to the programming jig, the desk charger and the pocket case. These are the real part files, and you can
  <a href="mechanical/README.md#see-it-move">turn them around in 3D</a>.</sub>
</p>

<p align="center">
  <img src="docs/images/plates/pod_exploded_infographic.jpg" alt="Exploded view of the pod with each part labelled: shell, chip antenna, nRF52832, radio island, power island, cell, flex, stiffener, base and optical window" width="100%">
</p>

<p align="center">
  <img src="docs/images/renders/pod_studio_dimensions.png" alt="Studio render of the pod with its dimensions: 20.9 by 11.0 by 5.45 mm" width="100%">
</p>

There's a short film too. We made it in November 2026, so the app and the flex have changed since then.

https://github.com/user-attachments/assets/29e595bc-7b6f-4664-8e52-f603c6576f4c

<p align="center"><sub><a href="docs/images/video/atrium_assembly_film_1080p.mp4">Download the film</a> (57 seconds)</sub></p>

## Get the app

You can use the app today without a pod. The demo comes with sample data, so you can look around and see what a day or a night
would look like.

<p align="center">
  <img src="docs/images/app/app_daily.jpg" alt="App screens: Welcome, Today, Heart, Sleep, Trends" width="100%">
</p>

<p align="center">
  <img src="docs/images/app/app_setup.jpg" alt="Setup screens: pairing, placement, signal check, device and skin pad" width="100%">
  <br><sub>Screens from the demo build, with sample data.</sub>
</p>

**On Android,** go to the [Releases page](https://github.com/Het-Bhavsar/Atrium/releases/latest) and pick the file with `demo` in its name. Most phones
need the one ending in `arm64-v8a`; older ones need `armeabi-v7a`. The file with `pod` in its name is for a real pod.

**On iPhone,** you'll have to build it yourself for now, with Flutter. [Here's how](app/android-ios/README.md).

## The story

In a Roman house, the atrium was the open hall in the middle. It had the sky for a roof, so the light came in there, and it was
where people met. Your heart has an atrium too. It's where the blood arrives before every beat.

I named the pod after both. It reads your pulse with light, and it's open.

The first board was 28 × 14 mm, far too big to forget you're wearing. So I moved the light sensor into a single part, chose a much
smaller battery, and split the electronics into two tiny boards, one in each rounded end, with the battery between them.

A lot of ideas didn't make it. I've kept them all, with the reasons, in [the longer story](docs/story.md) and in [`legacy/`](legacy/).

<p align="center">
  <img src="docs/images/plates/pod_placement.jpg" alt="Line drawing of a head from the side: the pod upright in the temporal hollow, beside the eye" width="100%">
  <br><sub>You wear it upright in the temporal hollow, about a thumb-width behind the eye.</sub>
</p>

## How it sticks on

For now, with pimple patches, the ones you get at a pharmacy. They're made for skin, they're cheap and they're easy to find, and
that's enough for the first tests.

The finished pod needs something better. A pimple patch is meant to last a few hours, and you'd wear this through sleep, sweat and
showers. We want a proper medical adhesive that's kind to skin, from a company that makes them, such as Solventum
(it used to be 3M's healthcare business). We haven't chosen one yet.

If you try it yourself, **cut a hole in the patch over the sensor.** Otherwise light leaks through the patch and spoils the reading. There's a
[short guide](docs/mechanical.md#early-prototypes-pimple-patches).

## Inside

There are two boards, one in each end. The bigger one has the processor, the Bluetooth antenna and the light sensor. The smaller one has the
charger and the motion sensor. The flex runs under the battery and joins them. I routed every track by hand.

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

The pod lives in a pocket case that charges it. We've also drawn a desk charger, called the Plinth, for a later build.

<p align="center">
  <img src="docs/images/plates/case.jpg" alt="Charging case, open, with the pod in its nest" width="100%">
</p>

<p align="center">
  <img src="docs/images/plates/layout_case.jpg" alt="Charging case board layout, top" width="100%">
</p>

## What's next

First, a pod that works, worn by real people. After that, here's what I'd most like to do.

### Make it smaller

The pod is 20.9 mm long, mostly because we use a battery off the shelf and because of how the charging contacts are laid out. With a
battery made to fit, and the contacts turned sideways, it could be about 18 mm and last just as long. That's on paper, and
[here's the working](docs/research/next-pod.md#1-custom-cell).

So we've written down exactly what that battery should be, with a drawing. **If you make batteries, or know someone who does, please
[have a look](docs/cost/custom-cell-quote-request.md).** And if you're designing something tiny yourself, take the request and change the numbers.
It covers the things a battery maker will ask you about.

<p align="center">
  <img src="docs/images/research/custom_cell_outline.png" alt="Outline of the custom battery: 13.2 by 8.8 mm, 4.1 mm thick in the middle with a thinner step at each end" width="60%">
  <br><sub>The battery we'd like: thick in the middle, with a thin step that sits over each board.</sub>
</p>

### Talking through bone

When you talk, your skull vibrates, and the pod sits right on it. One day you might tap the pod, say something quietly, and have an
assistant on your phone hear you without any microphone. Later still, you might hear the answer through the bone, with nothing in your ear.

It can't do that today. The motion sensor can pick up your voice, and we can record it for research. Turning that into words
needs speech recognition trained on this kind of sound. Hearing an answer needs a part that isn't on the board.

If you want to work on this, you don't have to start from nothing. I've put [everything we've learned in one
place](docs/research/bone-conduction.md): how it works, what other people have found, open recordings you can use, and what the next board needs.

### Can it see blood flow in the brain?

People ask me this a lot. **No, it can't.** No sensor can when its light and its detector sit this close together. I hoped it
would, so I checked.

<p align="center">
  <img src="docs/images/research/light_depth_explainer.jpg" alt="How deep light travels at 2 mm and at 30 mm spacing" width="100%">
</p>

How deep the light goes depends on the distance between where it enters and where it's picked up. In the pod that's about 2 mm. In our
simulations the green light never gets past the scalp. With red and infrared, the brain is **0.1 % of the pulse at most**. What you're seeing is
the artery that feeds the scalp.

We tried a second detector 18.5 mm away. The brain's share rose to about 1 %, but about three quarters of the signal was jaw muscle, so
we dropped it. Researchers who do this properly use about 3 cm, and even then the brain is only about 10 % of what they see.

So if a small gadget says it reads blood flow in your brain, ask how far apart its light and detector are, and what it was tested
against. I've written up [the full answer](docs/brain-blood-flow.md), and [the study and its data](docs/research/brain-blood-flow/README.md) are here too.

If one of these is something you'd enjoy working on, look at the [roadmap](docs/roadmap.md) and open an issue. I'd love the help.

— Het

## What it costs to make

If you made 1,000, each set would cost about **$40 (₹3,800)**. A set is a pod, a charging case, ten skin pads and a box.

| | Per set |
|---|---:|
| Pod and skin pads, materials | $27.25 |
| Charging case, materials | $6.05 |
| Box and cable | $1.50 |
| Factory charge, 15 % | $5.22 |
| **Total** | **$40.02** (about ₹3,802) |

This is for the smaller pod with the made-to-fit battery, which isn't designed yet. With today's pod it would be $38.97.

The prices for the electronics are real. We looked them up on 1 January 2027. The battery, plastic, silver plating, adhesives and box are
our best guesses until someone gives us a quote. Moulds, shipping, tax and certification aren't included, so please don't read this as a selling price.
[Every line is here](docs/cost.md), and if you know a better price for any of it, tell us.

## At a glance

The exact details, for people who want them.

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

You don't have to be an engineer. Wear-testing, clearer writing, a better picture or a good question all help. So do firmware, app work,
signal processing and mechanical design. Start with [`CONTRIBUTING.md`](CONTRIBUTING.md), or just open an issue and say hello.

## Not a medical device

Atrium is for wellness and research. It can't diagnose or treat anything, so please don't make health decisions from what it shows.
If something worries you, see a doctor.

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
