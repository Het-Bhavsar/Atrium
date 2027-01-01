# Next pod: custom cell, jaw-muscle sensing, voice filtering and rigid-flex

Ideas for a pod after EVT. The first three were checked on 30 December 2026: they are calculations, simulations and published studies.
Rigid-flex was decided on 1 January 2027. Nothing here has been measured on a pod, and nothing here changes the EVT boards.

| Idea | Verdict | What it needs |
|---|---|---|
| **Custom cell, shorter pod** | Holds up, but the cell alone is not enough | A new flex with the charging contacts turned across the pod, and a stepped cell to keep the battery life |
| **Muscle contacts (EMG) for jaw clenching** | Holds up; the pod already sits on the right muscle | Two or three skin contacts, a proper EMG chip and a new skin pad |
| **Filtering for bone-conducted voice** | Plain filters are easy but do almost nothing for clarity | A noise remover and speech recogniser trained on real pod recordings |
| **One rigid-flex board** | [Laid out](../../hardware/pod/rigid-flex/README.md), ready to quote | A factory that makes fine-pitch (HDI) rigid-flex, and a housing to match |

## 1. Custom cell

**What sets 20.9 mm today is the row of charging contacts, not only the cell.** VIN sits at the exact centre of the pod so
that it charges either way round, with a ground pad 2.2 mm to each side along the pod. From the flex stiffener's edge to the
pod's tip is 7.60 mm, and half the contact row needs 2.85 mm more. That makes 10.45 mm for half a pod, or 20.9 mm.

Turning the row across the pod keeps either-way charging and lowers that limit to 16.5 mm. Both boards can stay as they are.
New parts: flex, stiffener, shell, base, skin pad, Plinth, case nest and pins, and the programming jig.

Capacity, scaled from today's cell (30 mAh in 9.1 × 8.8 × 4.1 mm, 338 Wh/L):

| Pod length | Plain block cell | Stepped cell that also fills the space above both boards |
|---|---|---|
| 20.9 mm | 30 mAh | 39 mAh |
| 19 mm | 24 mAh | 33 mAh |
| 18 mm | 20 mAh | 30 mAh |
| 17 mm | 17 mAh | 27 mAh |

- A 17 mm pod with a plain block cell would last a little over half as long on a charge as today's.
- **A stepped cell keeps today's 30 mAh at about 18 mm on paper.** About 1.6 mm above the boards is empty today.
- The stepped figures are an upper limit: they ignore the cell's seal, tabs and protection board.
- The step over the radio board ends 1.5 mm from the antenna. A cell is metal foil, so this needs an antenna simulation first.
- Suppliers of shaped cells quote tooling plus a minimum of about 2,000 to 3,000 pieces, so this is a production step.
  Decide it before the injection moulds are cut ([cost](../cost.md#the-smaller-pod-for-a-bulk-order)).

## 2. Muscle contacts for jaw clenching

The pod sits on the front of the temporalis, one of the muscles that closes the jaw. Published work on that muscle:

- Eyeglasses with muscle contacts found eating with an F1 score of up to 99.2 % in 122 hours of daily life, 10 people
  ([Zhang and Amft 2020](https://doi.org/10.3390/s20020557)).
- One side only, asleep: 87.8 % of jaw-muscle events found, but only 53.2 % of what it flagged was real, against four
  muscles together; 10 people with sleep apnoea ([Li et al. 2022](https://doi.org/10.5664/jcsm.9940)).
- Readings repeat well with contacts 30 mm apart and less well when closer
  ([Castroflorio et al. 2006](https://doi.org/10.1016/j.jelekin.2005.08.007)). The pod has room for about 11 mm.

**The motion chip's own electrode input is not good enough.** U11 has two electrode pins, tied to ground on EVT. ST gives
240 samples a second and 54 µV of noise (ST1VAFE6AX data sheet, the sister part with the same channel). Its mains filter
cuts everything above 14.8 Hz, which removes the muscle signal. It also needs the accelerometer in its high-performance
mode, about 0.2 mA in all, roughly what the whole pod uses on average in smart mode.

Share of quarter-second windows caught in simulation, contacts 11 mm apart, one false window a minute:

| Clench strength (as a 20 mm pair would read it) | 25 µV | 50 µV | 100 µV | 200 µV |
|---|---|---|---|---|
| Motion chip's electrode input | 4 % | 38 % | 99 % | 100 % |
| EMG chip, 1,000 samples a second, 2 µV noise | 100 % | 100 % | 100 % | 100 % |

The model assumes how strong a clench reads and leaves 20 µV of mains hum. It has no movement artefacts or drying contacts,
which are the real difficulty.

- **Contacts:** two on the skin side at the ends of the free area, along the muscle fibres, and probably a third for
  reference. They need openings or conductive patches in the skin pad, and skin-safe metal.
- **Try the motion chip first.** Clips of clenching and chewing can already be recorded on EVT pods. Add EMG only if motion
  cannot tell clenching, chewing and talking apart.
- **What it may say:** a count or trend of clenching for wellness. It must not diagnose teeth grinding.

## 3. Filtering for bone-conducted voice

The wider picture, with studies and datasets, is in [bone conduction](bone-conduction.md).

Four computer voices through the pod's voice simulator, three noise seeds each. Scores are STOI (0 to 1, higher is clearer):

| Filter on the pod signal | Still | Walking | Vehicle |
|---|---|---|---|
| Almost none (10 Hz) | 0.65 | 0.59 | 0.48 |
| High-pass at 85 to 100 Hz | 0.65 | 0.60 | 0.48 |
| High-pass at 200 Hz | 0.61 | 0.59 | 0.48 |
| High-pass at 100 Hz and simple noise reduction | 0.63 | 0.58 | 0.45 |

The table is the EVT channel (3.3 kHz). The chip's voice channel (8 kHz) scores about 0.05 higher still and 0.04 higher walking.

- **Keep a high-pass at 85 to 100 Hz.** It takes out steps and sway before the sound is compressed. STOI only looks above
  about 150 Hz, so it cannot show that benefit.
- **Do not go higher, and do not add simple noise reduction.** Both made speech less clear.
- **What is missing is high-frequency detail and separation from vehicle vibration.** That takes a trained noise remover and
  a recogniser trained on this sensor, both on the phone. They need recordings from several people on real pods.
- **Hardware that helps more than any filter:** a firm path from the skin to the motion chip, and its low-noise voice
  channel, which the nRF52832 cannot clock directly (O-52).

## 4. One rigid-flex board

Today a pod is two rigid boards and a separate flex, joined at 20 small pads. In the next version they are one board: the flex
layers run through both rigid ends, with the gold charging contacts on the flex as now.

- **No joining.** The factory places the parts and tests the whole board in one go, and it can only go together one way.
- **Room.** The 10 joining pads on each board go away.
- **Laid out on 1 January 2027** with today's parts in today's places, and checked on the files
  ([board, checks and factory notes](../../hardware/pod/rigid-flex/README.md)). The 5.45 mm height stays. The flex leaves the middle
  of each board edge and bends down beside the cell.
- **Length:** 23.0 mm with today's cell, because each board edge grows 0.80 mm to keep its holes away from the flex. Re-using the
  space of the joining pads brings it to about 21.4 mm [EST]. The custom cell can take it lower.
- **To work out:** the factory's answers on the stack and the bends, the antenna feed on that stack, and price and minimum order.
- **Why not a plug-in flex connector?** A 10-way, 0.35 mm pitch board-to-board connector needs about 2.2 × 3.3 mm of board for
  its solder pads. The radio island has about 1.8 mm between its inner edge and the optical sensor, and bottom parts can be at most
  0.80 mm tall. It would mean a longer pod and two more parts on each joint; rigid-flex needs neither.
- **With the custom cell:** the shorter cell turns the charging contacts, which changes this board's flex. Settle the cell before a
  bulk order, so both changes share one layout.

## Order of work

1. EVT: record talking, clenching, chewing, walking and vehicle clips on several people; measure real battery current.
2. Bench: muscle contacts 11 mm apart with an EMG evaluation board, next to the pod's motion signal.
3. Simulate the antenna with a stepped cell, then ask cell makers for a drawing, a price and a minimum order.
4. Send the [rigid-flex board](../../hardware/pod/rigid-flex/README.md) to factories for their stack, limits, price and minimum order.
5. Decide the next pod's size, board, contacts and voice channel together, because they share the same space and battery.
