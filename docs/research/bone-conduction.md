# Bone conduction: talking to the pod without a microphone

When you speak, your skull vibrates. The pod sits on thin skin over that bone, so its motion chip can feel your voice. That
could let you tap the pod and talk to an assistant, with no microphone listening to the room.

This page collects what we know, so anyone can pick it up. **None of it works as a product yet.** It is research: simulations
and published studies. Nothing has been measured on a pod.

## Where it stands

| | Today |
|---|---|
| **Feeling your voice** | The motion chip on the board (LSM6DSV16BX) is made for this. The firmware has a research mode that records its vibration at 3.84 or 7.68 kHz |
| **Its best voice channel** | Not usable on this board. The chip needs a clock our processor cannot give it (O-52) |
| **Turning it into words** | Not built. It needs speech recognition trained on this kind of sound |
| **Hearing an answer through the bone** | Not possible on this board. It needs a vibrating part and its driver, and there is no room for them yet (O-61) |

## How it would work

```mermaid
flowchart LR
  A[You tap the pod and speak] --> B[Skull vibrates]
  B --> C[Motion chip in the pod]
  C -->|Bluetooth| D[Your phone]
  D --> E[Clean up the sound]
  E --> F[Speech to text]
  F --> G[Assistant or note]
```

The pod only records and sends. All the thinking happens on the phone, because speech recognition does not fit on the pod.

## What the studies say

- **Bone carries low sounds only.** Earbud measurements on 17 people show the voice falling away steeply above about 400 Hz [1].
  Speech sounds muffled because the "s", "f" and "t" sounds are mostly missing.
- **Ordinary speech recognition fails on it.** On a throat sensor it got 84 % of characters wrong, against 5.5 % with a normal
  microphone. After a clean-up model it was 24 % [2].
- **Training fixes most of that.** A head-worn motion sensor got down to about 8 % of words wrong after 15 minutes of
  training on one person's voice. For someone it had never heard, it was 37.5 % [3].
- **The side of the head is a hard place.** In the largest open dataset, the pickup there did worst of five body sensors [4].
- **Big gaps are open.** For Indian languages we found one five-word Tamil study and no public dataset. We found no dataset with real
  vehicle vibration in it either.

## What our own simulation says

| Filter on the pod's signal | Still | Walking | Vehicle |
|---|---|---|---|
| High-pass at 85 to 100 Hz | 0.65 | 0.60 | 0.48 |
| The same, with simple noise reduction | 0.63 | 0.58 | 0.45 |

Scores are STOI: 0 to 1, higher is clearer. Simple filters don't help. Our model is also too kind above about 1 kHz, so expect
real recordings to be worse. More in [next pod](next-pod.md#3-filtering-for-bone-conducted-voice).

## What the next board needs

1. **A way to read the voice channel:** a processor with the right audio port, or the normal channel with more noise (O-52).
2. **A firm path from skin to chip.** This matters more than any software.
3. **A small vibrating part,** first to tell you it heard you, and later perhaps to play an answer.
4. **Battery.** Talking is cheap: 50 short commands a day is about 1 to 2 % of the battery. Waiting for a tap all day costs much more.

## How you can help

- **Record.** About 40 people reading the same sentences with a pod and a normal microphone at once, sitting, walking and in a vehicle.
- **Measure vibration.** A silent wearer in a rickshaw, bus and car.
- **Train.** Two open datasets may be used commercially with credit: [Vibravox](https://huggingface.co/datasets/Cnam-LMSSC/vibravox)
  (French) and [TAPS](https://huggingface.co/datasets/yskim3271/Throat_and_Acoustic_Pairing_Speech_Dataset) (Korean), both CC BY 4.0.

**Stream it:** the pod's raw bone vibration can go live to your computer and into your own code, on its own or together with the
light, motion and gyroscope: [live signals](../../app/live-signals/README.md).

**Privacy:** recording should only start when you ask, and only with consent. Voice recordings of volunteers never go in this repository.

## References

1. Weyer and Jax. Own-voice vibration measured with earbud accelerometers. [arXiv 2609.02165](https://arxiv.org/abs/2609.02165)
2. Kim, Song and Chung. TAPS: throat and acoustic paired speech. [arXiv 2502.11478](https://arxiv.org/html/2502.11478v2)
3. Sui et al. TRAMBA: speech enhancement on wearables. [arXiv 2405.01242](https://arxiv.org/abs/2405.01242v3)
4. Hauret et al. Vibravox: speech from body-conduction sensors. [arXiv 2407.11828](https://arxiv.org/html/2407.11828v4)

Also useful:

5. He et al. VibOmni: bone-conduction speech with a wearable's motion sensor. [arXiv 2512.02515](https://arxiv.org/html/2512.02515v1)
6. Joubaud et al. Listening tests for body-conduction speech. [arXiv 2506.04495](https://arxiv.org/html/2506.04495v1)
7. ST. [LSM6DSV16BX data sheet](https://www.st.com/resource/en/datasheet/lsm6dsv16bx.pdf)
