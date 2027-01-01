# Live signals

See, record and use the pod's raw signals on your own computer: light (PPG), motion and bone vibration. Nothing is hidden or
filtered. You get the samples as the sensors made them.

<p align="center">
  <img src="../../docs/images/app/live_signals.jpg" alt="The live signals page with green, infrared, red and room light traces and three motion traces" width="100%">
  <br><sub>The page running its demo, with made-up signals.</sub>
</p>

## Use it

1. Download this folder and open `index.html` in Chrome or Edge, on a Mac, Windows, Linux or Android.
2. No pod yet? Press **Try it without a pod**.
3. With a pod: close the phone app, take the pod off its charger, and press **Connect the pod** within a minute. Say yes if your
   computer asks to pair. You only pair once.
4. Press **Start recording**, then save it as tables (CSV) or as one raw file.

There's nothing to install, no account and no server. The signals go from the pod to your computer and stop there, unless you save
them or send them on.

## What you get

| Choose | Light | Motion | Bone vibration | About how long on a charge |
|---|---|---|---|---|
| Everyday | Green, 25 a second | 15 a second | | 3 to 4 days |
| Fast | Green, infrared, red and room light, 100 a second | 120 a second | | 20 hours |
| Fastest | The same four, 200 a second | 120 a second | | 11 hours |
| Bone vibration | | | 3,840 a second | 24 hours |

The battery times are estimates until we measure them. Everyday assumes the pod's normal mode; in another mode you get that mode's lights.

Motion is the accelerometer, in three directions. Bone vibration is the same sensor running much faster, in the one direction that
points into the skin, so it can pick up your voice. While it runs, the light is off.

## Use it in your own program

Run this, then switch on **Send live to** on the page:

```bash
python3 receive.py
```

It needs only Python 3. Each packet arrives as one line of JSON, and `on_packet()` is where your code goes:

```json
{"kind": "light", "rx_ms": 1798815872271, "pod_ms": 5400, "rate_hz": 100, "sequence": 67, "counts": {"green": [91996, 92017], "ir": [140005, 139973]}}
{"kind": "motion", "rx_ms": 1798815872301, "pod_ms": 5410, "rate_hz": 120, "sequence": 54, "mg": [[-980, 12, 118], [-979, 13, 119]]}
{"kind": "bone", "rx_ms": 1798815880120, "pod_ms": 9012, "rate_hz": 3840, "sequence": 301, "index": 34615, "gap": false, "mg": [0.061, -1.220]}
```

Any language works: the page sends a plain HTTP POST to the address you type.

To talk to the pod without this page, the whole Bluetooth interface is in [`ble_gatt.md`](../../docs/ble_gatt.md), sections 4.2 to 4.4.

## The files

They're the same as the phone app's, so one script reads both. The columns are explained under
[raw recordings](../android-ios/README.md#raw-recordings-research).

| File | One row is |
|---|---|
| `…-ppg.csv` | one light sample: time, colour, value |
| `…-motion.csv` | one motion sample: time, x, y, z in mg |
| `…-vibration.csv` | one bone vibration sample: time, number, mg |
| `….bin` | every packet exactly as the pod sent it |

If packets get lost on the way, the page counts them, and the sequence numbers in the files show where.

## If you share recordings

Bone vibration can contain the wearer's voice, and pulse is health data. Share recordings only if the person agreed, and use a number
instead of a name.

## Checks

```bash
node --test
```

The test packets were made by the pod's own firmware code. The page is ready for the first pods, and has been tried with a stand-in
pod in the browser. Code: `stream.js` (packets and files), `index.html` (the page), `receive.py` (your program). Licence: Apache-2.0.
