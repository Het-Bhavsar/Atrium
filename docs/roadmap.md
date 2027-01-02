# Roadmap

Where Atrium goes after EVT, and where help is most useful. Items marked **help wanted** are good places to start.

## EVT: build and measure

- Done: the pod islands fabricated, assembled and X-rayed, and the flex jumpers and charging-case boards made. In hand since 1 January 2027.
- Done: the first pod connected, powered and flashed ([guide](getting-started-nordic.md)). It runs, its light, motion
  and charging chips answer, it reads a clear
  pulse from a fingertip, and it took a software update from a phone over Bluetooth (2 January 2027).
- Now: the live raw signals (O-70), the update from the Atrium app (O-44), then the cell.
- For the next pods: print the [flex holder](../mechanical/README.md#flex-holder) and connect the flex in it
  ([how](build-assembly-test.md#3-pod-flex-to-islands)).
- Get quotes for the [rigid-flex board](../hardware/pod/rigid-flex/README.md) of the next build, which arrives connected (O-71).
- Print the jig, then the pod shell and base ([which file](../mechanical/README.md#which-file-to-print)).
- Charge the first pods on two pogo pins ([how](pogo-charging.md)); pick the pin (O-67).
- Next: meter, flash and power the charging-case board ([steps](build-assembly-test.md#9-charging-case)). Choose its four
  pogo pins (O-40), then assemble the first cases.
- Assemble the first complete pods. Wear them with pimple patches for short trials ([how](mechanical.md#early-prototypes-pimple-patches)).
- Bring-up: rails, radio, optical module, IMU, charging, case feed (`docs/flashing-and-test.md`).
- Tune the antenna match on a VNA in the closed pod.
- Measure battery life in Full, Smart and Lite modes.
- Measure heart rate against a chest strap at rest and walking; publish the result. **Help wanted**
- Skin-pad wear test on the production tape: five people, both sides, a night and a day. **Help wanted**

## DVT: make it repeatable

- Production test jig and an end-of-line test that writes a calibration record.
- Injection-moulded shell and base; NCVM finish trials.
- Skin-friendly production adhesive: samples from Solventum (3M's former healthcare business) and others, then the wear test (O-34, O-19).
- Cell supplier drawing with tolerances and a welded tab.
- Firmware: signed OTA updates, debug lock for production.
- App: background sync on Android and iOS, Health Connect and HealthKit export. **Help wanted**

## Next version

Details in [`research/next-pod.md`](research/next-pod.md); none of it changes the EVT boards.

- **Rigid-flex board.** The two boards and the flex made as one piece, so it arrives connected and ready to fold into the pod.
  Laid out and ready to quote ([files](../hardware/pod/rigid-flex/README.md)). Next: a factory, then a housing to match.
- **Custom cell.** A stepped cell and charging contacts turned across the pod: about 18 mm long with today's 30 mAh on paper,
  or 17 mm with about 27 mAh. A smaller cell alone does not shorten the pod. This is the version to make in bulk, so decide it
  before paying for moulds ([cost](cost.md#the-smaller-pod-for-a-bulk-order)).
- **Muscle contacts (EMG) for jaw clenching and chewing.** Two or three skin contacts and an EMG chip, if the motion chip
  cannot do it alone. Wellness trend only, no diagnosis.
- **Voice** ([all we know](research/bone-conduction.md)). Bone-conduction audio and a voice pickup for tap-to-talk with an AI assistant. Designed on paper, left out of EVT.
  Plain filters add little, so it needs a noise remover and a recogniser trained on real pod recordings. **Help wanted**
- **Deeper optics (research).** A source–detector spacing of about 3 cm (the fNIRS approach) is what reaches the brain; the
  pod's 2 mm spacing stays in the scalp. Needs a different form factor and validation, and makes no claim until then.
  **Help wanted**

## Signal and algorithms

- Sleep staging and recovery formulas validated on recorded nights. **Help wanted**
- Motion-artefact rejection for heart rate during walking and chewing. **Help wanted**
- **Open raw signals:** light, motion, turning (gyroscope) and bone vibration stream live to a computer, one at a time or all at
  once ([live signals](../app/live-signals/README.md)). Next: the first recordings with a pod, and a shared set of recordings from people who agree to it. **Help wanted**
- Relative blood-oxygen trend (research only), with its limits stated.
- **Stroke volume: not planned.** Impedance cardiography needs a bioimpedance front end and tetrapolar electrodes across
  the chest, and the pod has neither. PPG from the temporal region reads scalp. A head-ballistocardiography trend at
  rest is a bench question only ([`research/stroke-volume.md`](research/stroke-volume.md)).

## Openness

- Native KiCad versions of the schematics and boards. **Help wanted**
- OSHWA certification: done, UID IN000108 (14 November 2026, version 0.1.0-evt).
- Translations of the app and the docs. **Help wanted**
