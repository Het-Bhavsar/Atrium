# Quote request: custom-shaped 30 mAh battery

A draft to send to a shaped-cell maker such as Grepow. **Not sent to anyone yet.** Fill in the parts in [brackets] first. Why we want this cell, and
what it does to the cost, is in [cost](../cost.md#the-smaller-pod-for-a-bulk-order).

Attach the picture below.

---

**Subject:** Quote request: custom-shaped 30 mAh Li-Po cell for a wearable

Hello,

We are developing a small wearable sensor worn on the side of the head. We would like a quote for a custom-shaped
lithium polymer cell. This is an early request: please tell us what is realistic, and suggest changes to the shape if they make it
easier to build.

**1. Shape**

One cell, 4.1 mm thick in the middle, with a thinner step at each end. The top face is flat.

| | Largest size, as delivered |
|---|---|
| Overall | 13.2 × 8.8 × 4.1 mm, seals included |
| Middle, full thickness | 6.2 mm long, 4.1 mm thick |
| Step A | 3.2 mm long, 1.5 mm thick, end rounded to R 4.6 |
| Step B | 3.8 mm long, 1.9 mm thick |

If two steps are not practical, please quote these as well:

- **Option 2:** the middle block with step B only.
- **Option 3:** a plain block, 6.2 × 8.8 × 4.1 mm.

**2. Electrical**

| | What we need |
|---|---|
| Capacity | 30 mAh typical for the full shape. Please tell us the real minimum for each option |
| Voltage | 3.7 V nominal, 4.20 V charge |
| Charge current | 15 mA |
| Average load | About 0.25 mA |
| Peak load | Short pulses of about 30 mA |
| Lowest voltage in use | 3.3 V under load |
| Internal resistance | 2 Ω or less at 25 °C, when new |
| Cycle life | 300 cycles or more to 80 % of capacity |
| Temperature | Charge 0 to 45 °C, use −10 to 50 °C |
| Protection | None in the cell. Our board has a protection chip. Please tell us if you require your own |
| Connection | Two bare tabs, both from the step A end. Please propose length and position |

**3. Please quote**

| Quantity | Price per cell |
|---|---|
| Samples, 20 pieces | |
| 1,000 | |
| 3,000 | |
| 10,000 | |

And please tell us:

1. The tooling or mould fee, and whether it is refunded at volume.
2. Your minimum order for this shape.
3. Lead time for samples and for production.
4. The most the cell swells over its life, in each thickness.
5. Size tolerances.
6. Which reports you can supply: UN 38.3, IEC 62133-2, a safety data sheet, and BIS (IS 16046-2) for India.
7. Shipping terms to India.

We can sign a confidentiality agreement before sharing 3D files.

Thank you,

[Name]
[Company]
[Email and phone]

---

![Outline of the custom cell, top and side view, with dimensions in millimetres](../images/research/custom_cell_outline.png)

## Before sending

- **These sizes come from a calculation, not a finished design.** They fit an 18 mm pod on paper ([next pod](../research/next-pod.md#1-custom-cell)). Ask for
  prices, but do not order tooling from them.
- **30 mAh is the best case.** Seals and tabs take room, so expect the maker to offer less.
- **The antenna is not checked yet.** Step B ends 1.5 mm from it, and a cell is wrapped in metal foil. Option 2 has the same problem; option 3 does not reach that far.
- The load, resistance, cycle and temperature figures are what we ask for. Peak load still has to be measured on a real pod.
