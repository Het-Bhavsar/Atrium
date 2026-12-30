# App design

`prototype/index.html` is a clickable prototype of the Atrium phone app with sample data. Open it in a browser. The panel beside the phone jumps to any screen and sets:
- the build (EVT or V1)
- the theme and the time of day
- the pod and Plinth state and the data state
- notifications

## Build

The app will be Flutter, with Pigeon for the native parts: BLE and background sync, firmware update (Nordic Device Manager, MCUmgr SMP), and HealthKit / Health Connect. The split is in `docs/FEATURES.md` (App). Work starts after the design is approved.

## Direction

- **Matte graphite, white, and your own light.** No photographs, skies or drawn scenes. Today opens on flat graphite with the day as an arch of light: a ray for every ten minutes, midnight at the left foot, noon at the top. Drag the light along it to read any minute. Detail pages put the reading, drawn as light, on the same graphite, with one sentence and the charts on a white sheet below.
- **Doorways.** Each reading on Today is an arched tile; its page opens out of it and closes back into it.
- **Motion with a reason.** Lines grow in when a page opens and then breathe slowly; the heart figure beats at the resting pulse. With Reduce Motion everything stands still.
- **Light is the only colour in the data.** Green for heart rate, HRV and Recovery; infrared, drawn as violet, for sleep; red for Effort and warmth.
- **Score gauge.** The hall outline from the Atrium mark, filled along its length.
- **Type.** Newsreader (serif) for headings and numbers; the system sans for everything else.
- **Product imagery.** Only the product is ever pictured: the pod, its skin side, the Plinth and the box, rendered from the mechanical CAD in metallic silver. No people. Where the pod goes is a line drawing of a head.

## Screens and features

Feature numbers and status come from `docs/FEATURES.md`.

| Screen | Features | Status |
|---|---|---|
| Welcome, wellness notice | #23 | EVT |
| Bluetooth, lift off the Plinth, find and pair, pairing | #15, #17, #21 | EVT |
| Glasses question; fit and side; signal bar, then press 10 s | #24, #25, #26, #1, #18 | EVT |
| Baseline (three nights) | #7 | V1 |
| Today | #1, #3; adds #13 in V1 | EVT / V1 |
| Recovery, with its contributors | #7 | V1 |
| Heart; HRV section | #1; #2 | EVT; V1 |
| Sleep: stages, head position while asleep, time lying on the pod, overnight | #4, #5 | V1 |
| Effort: zones, workouts, active minutes | #6 | V1 |
| Skin temperature | #3 | EVT |
| Device: battery, measurement mode, Plinth charging, cold pause, skin contact, wear side, readings held, storage off | #16–#20, #26, #27 | EVT |
| Skin pad: change steps, pads left, switch sides | #25 | EVT |
| Pod software update | #21 | EVT |
| Settings: export | #22 | V1 |
| Settings: no account, local data, delete | #23 | EVT |
| Settings → Labs: oxygen trend, thermal and perfusion trends, eating prompt, cycle view, assistant | #8–#12, #14 | Later, off by default |

## Numbers

All readings are sample data. Hardware is the EVT pod: 20.9 × 11 × 5.45 mm, 30 mAh cell, charged on the Plinth.

**Battery.** 30 mAh × 95 % usable over the average day-and-night draw. Smart at 0.30 mA gives about 4 days, matching `docs/FEATURES.md` (3.6–8 days simulated). The Full and Lite draws are [ASSUMED] until EVT is measured. Battery % is shown in 10 % steps.

| Mode | Average draw | Full charge lasts |
|---|---|---|
| Full | 0.6 mA [ASSUMED] | about 2 days |
| Smart | 0.3 mA | about 4 days |
| Lite | 0.17 mA [ESTIMATE] | about 7 days; heart rate in bursts by day without HRV, full readings at night |

**Charging.** The pad comes off first, because it covers the contacts. The pod then sits on the Plinth either way round. Charging runs between about 0 and 45 °C and is slower when cold.

**Sync.** The pod holds about 16–22 h of readings, so the app syncs whenever it's near and warns after 12 h without a sync.

**Turn off for storage.** Only on the Plinth: tap Turn off, then lift the pod. It wakes on the Plinth.

**Skin pad.** Change it at every charge, when an edge lifts, or after 2 days; six to a card. The app counts pads, reminds at 48 h and suggests the other temporal region each time.

**Fit.**
- No glasses: the hollow above the cheekbone, a thumb-width behind the outer eye corner.
- Glasses: higher, at eyebrow level, with the arm just under the pod.
- Upright, window end up. The live signal bar then turns green, and you press for 10 s.

## Images

The app's own pictures (`assets/img/`) are renders from the mechanical CAD. The images in `prototype/img/` belong to the first prototype and were made for Atrium; the app no longer uses them.
- **Portraits:** generated with GPT Image 2.6; they show no real person.
- **Pod, Plinth and packaging:** rendered in Blender from the mechanical CAD.

Licence: CC BY-SA 4.0, like the other docs and images.

Wellness and research only. No screen makes a medical claim.
