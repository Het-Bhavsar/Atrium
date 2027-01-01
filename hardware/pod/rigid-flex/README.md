# Pod rigid-flex board (next build)

The two pod boards and the flex made as **one board**. It arrives connected, with every part fitted: nothing to solder between the
boards, and no way to join them the wrong way round.

**Stage:** layout done, ready to send to factories for a quote. Not made yet. The boards in hand are the
[radio island](../radio-island/), the [power island](../power-island/) and the [flex](../flex-jumper/).

![The rigid-flex board from below, and how it folds in the pod](pcb/Atrium_Pod_Rigid_Flex_overview.png)

## What changes, and what stays

| | |
|---|---|
| Circuit and parts | The same 52 fitted parts, in the same places on each board as the EVT pod. Same firmware and app |
| Joining pads | Gone: 10 on each board |
| Flex | Layers 3 and 4 of the boards run on through it. The five gold contacts keep their positions, so the charging case and the Plinth pins stay as they are |
| Length | **23.0 mm pod with today's cell** (20.9 mm now): each board edge grows 0.80 mm to keep its holes away from the flex |
| Housing | Shell, base, skin pad, jig, Plinth nest and case nest have to grow with it. Not drawn yet |
| Getting shorter again | About 21.4 mm [EST] by re-using the space of the old joining pads, or shorter with the [custom cell](../../../docs/research/next-pod.md#1-custom-cell) |

## For the factory

| Item | Value |
|---|---|
| Build | 6-layer rigid-flex, 1 + 1 + 2F + 1 + 1: the flex is layers 3 and 4, in the middle |
| Thickness | Rigid parts 0.82 mm. Flex core 25 µm polyimide with 12 µm copper on each side |
| Flat size | 23.66 × 9.8 mm. Flex 12.06 × 8.1 mm between the two rigid parts |
| Flex zone | No rigid material, solder mask or outer copper. Coverlay on both sides. No plated holes; four 0.60 mm holes for the base pins |
| Gold contacts | Five Ø1.0 mm pads on **layer 4**, facing down: coverlay windows Ø1.10 mm, ENIG |
| Stiffener | 0.10 mm steel, 8.35 × 7.90 mm, on the top side of the flex, open at the four holes |
| Bends | One at each end, next to the rigid edge: 0.40 mm radius at the flex centre, formed once, one copper layer in each bend |
| Track and gap | 0.10 mm |
| Holes | The EVT boards' set: laser 1–2 and 5–6, buried 2–5, skip 1–5 and 2–6 (stacked vias are fine), and through |
| Nearest to the flex edge | Hole centre 0.98 mm; copper on the other layers 0.50 mm |
| Impedance | Antenna feed 50 Ω ±10 %. Its width has to be set again for the factory's stack |
| Assembly | Both sides, 0.35 mm and 0.40 mm pitch ball-grid parts, X-ray, parts fitted while flat |

The zones, windows, stiffener and bends are drawn on the **document layer** (`Gerber_DocumentLayer.GDL`), because the layout
tool has no rigid-flex mode. Its 3D model shows the board flat and all one thickness.

**Questions to ask with the quote:**

1. Can you build this stack at 0.82 mm, and with which flex core and copper?
2. Is 0.98 mm from a hole to the flex edge enough? If not, what is the least?
3. Is a one-time 0.40 mm bend radius safe on this flex? If not, what is the smallest, and do you form it?
4. Can the contacts be bare ENIG on an inner layer through coverlay windows?
5. How do you panel and support it for parts on both sides?
6. Price and lead time for 5, 20 and 1,000, with parts fitted.

JLCPCB [does not offer rigid-flex](https://jlcpcb.com/capabilities/flex-pcb-capabilities). PCBWay [lists this 6-layer build](https://www.pcbway.com/pcb-products/6layered_Rigid_flex.html).

## Checked, 1 January 2027

All of it on the files, none on a made board.

| Check | Result |
|---|---|
| EasyEDA design rules | 0 errors |
| Copper traced from the Gerbers, independently of EasyEDA | Every net whole, no shorts, all five contacts on the right net. The same check passes on both released islands |
| Parts against the EVT boards | Same 52 parts and part numbers, same positions and angles |
| Solder paste against the built panel | The same, apart from the joining pads |
| Copper against the built panel | The same beyond 1 mm from the changed edges, apart from small differences in the ground fill and the panel's break-off holes |
| Bent flex in the pod, in 3D | Clear of the battery by 0.05 mm at the tightest corner, and clear of every part |
| Battery tabs | Land on the top of the power board as today; the flex leaves below them |

**Still to do:** the factory's answers, the antenna feed on its stack, and the longer housing.

## Files

| File | What it is |
|---|---|
| `pcb/Atrium_Pod_Rigid_Flex.PcbDoc`, `..._PCB.pdf`, `.step` | Layout (Altium format), layer prints, flat 3D model |
| `production/Atrium_Pod_Rigid_Flex_gerber.zip` | Gerbers, drills and the flying-probe file, one board, no panel |
| `production/..._BOM.csv`, `..._CPL.csv` | Parts and placement. C10, C40 and C42 stay empty, as on the EVT boards |
| `production/..._IPC-D-356A.ipc` | Netlist for the factory's electrical test |

The circuit is drawn in the [radio](../radio-island/schematic/) and [power](../power-island/schematic/) schematics. In the
[EasyEDA project](../../easyeda/) this board is called `Pod_Islands_Panel_4x5_PCB_2`.
