# What 1,000 sets cost

One set is a pod, a charging case, ten changeable skin pads (5 pairs) and the box. The pod here is the [smaller bulk version](#the-smaller-pod-for-a-bulk-order)
with a custom-shaped battery from a maker such as Grepow. That version is not designed yet. Prices were read on **1 January 2027** (Mouser's are from
26 December 2026). One lakh is 100,000. Rupees are at
₹95 to the dollar.

| For 1,000 sets | Per set | | All 1,000 |
|---|---:|---:|---:|
| Pod and ten skin pads, materials | $27.25 | ₹2,589 | ₹25.9 lakh |
| Charging case, materials | $6.05 | ₹575 | ₹5.7 lakh |
| Box and cable | $1.50 | ₹142 | ₹1.4 lakh |
| Factory (EMS) charge, 15 % | $5.22 | ₹496 | ₹5.0 lakh |
| **Total to make** | **$40.02** | **₹3,802** | **₹38.0 lakh** |

The pod with its pads comes to $31.34 (₹2,977) with the 15 % factory charge, and the case to $6.96 (₹661).

**How sure are we?** The electronic parts are real prices at this quantity. The battery, casing, plating, flex, adhesives, box and a few small parts are
our estimates: about $11.65 of each set. They need real quotes (O-69). The 15 % factory charge is a planning figure, not a quote.

**Not included:** moulds and fixtures, which are a [one-time capital cost](#moulds-a-capital-cost-not-part-of-the-bom), freight, import duty, GST, certification (BIS, WPC, CE, FCC, battery transport tests), rejected units,
warranty, and our own time. So this is what it costs to make, not a selling price.

## The pod

| | Per unit | | Basis |
|---|---:|---:|---|
| Electronic parts, 52 per pod | $20.11 | ₹1,911 | Live price |
| Two 6-layer HDI boards | $0.44 | ₹42 | November 2026 quote, part estimated |
| Flex with steel stiffener | $0.50 | ₹48 | Estimate |
| Battery, 30 mAh custom shape (Grepow or similar) | $2.50 | ₹238 | Estimate, no quote yet |
| Casing, plastic: shell and base, moulded PC | $1.00 | ₹95 | Estimate |
| Casing, plating: silver (NCVM) and hard coat | $0.80 | ₹76 | Estimate |
| Casing: window gasket | $0.15 | ₹14 | Estimate |
| Adhesives inside: glue, gel and tape | $0.25 | ₹24 | Estimate |
| Adhesive on the skin: ten changeable pads (5 pairs) | $1.50 | ₹142 | Estimate, $0.15 a pad |
| **Pod, materials** | **$27.25** | **₹2,589** | |

**Three chips are 86 % of the electronics:**

| Part | What it does | Each, at 1,000 | Priced at |
|---|---|---:|---|
| MAXM86161AEFD+T | Optical sensor | $9.73 | DigiKey |
| LSM6DSV16BXTR | Motion, and the bone-conduction channel | $4.44 | DigiKey |
| nRF52832-CIAA | Processor and Bluetooth | $3.05 | Mouser |

LCSC had fewer than 300 of the motion chip and the processor, and none of the optical sensor, on the day we looked. That is why
those three, and the 1.8 V regulator, are priced at DigiKey or Mouser. Everything else is at LCSC's list price.

## The charging case

| | Per unit | | Basis |
|---|---:|---:|---|
| Electronic parts, 59 per case | $1.45 | ₹138 | Live price |
| 2-layer board | $0.20 | ₹19 | Estimate |
| Four spring pins (not chosen yet) | $0.40 | ₹38 | Estimate |
| Battery, 500 mAh | $1.15 | ₹109 | Retail price, ₹109 before GST |
| Magnets, hinge pin, foam | $0.35 | ₹33 | Estimate |
| Casing, plastic: tub, deck, lid, button, light pipe (not plated) | $2.50 | ₹238 | Estimate |
| **Case, materials** | **$6.05** | **₹575** | |

LCSC also had fewer than 1,000 of the case's processor (CH32V003F4U6) and its button (SKSCLAE010). Order those early.

## Casing, plating, adhesives and box together

| | Per set | |
|---|---:|---:|
| Plastic, pod and case | $3.50 | ₹332 |
| Silver plating and hard coat, pod | $0.80 | ₹76 |
| Window gasket | $0.15 | ₹14 |
| Adhesives: inside the pod, and ten skin pads | $1.75 | ₹166 |
| Box, tray, USB cable, leaflet | $1.50 | ₹142 |
| **Together** | **$7.70** | **₹732** |

These lines are already in the totals above. All of them are estimates.

## Moulds: a capital cost, not part of the BOM

Moulds and fixtures are bought once and used for every pod after that, so they are not in any figure above. As a rough budget: $5,000 for
the pod, $8,000 for the case and $1,500 for test fixtures, all estimates. Published guides put a small, simple mould between $1,000 and $5,000.

## Skin pads are changed often

A pad is used once and thrown away, so the box needs spares. Ten pads (5 pairs) is what we count here, enough for
about 20 days at one pad every two days. Each extra pad adds about
$0.17 with the factory charge. The pad card drawn today holds six, so the card needs a new layout for ten. Refill packs would be sold
separately and are not in this cost.

## The smaller pod, for a bulk order

Today's pod uses a battery off the shelf. In bulk it makes sense to have one made to shape, by a shaped-cell maker such as
Grepow. On paper that gives **about 18 mm instead of 20.9 mm with the same 30 mAh**. The working is in
[next pod](research/next-pod.md#1-custom-cell).

| | Today's pod | Smaller pod |
|---|---|---|
| Length | 20.9 mm | About 18 mm, not proven |
| Battery | 30 mAh stock cell, $1.58 | 30 mAh shaped cell, about $2.50 (estimate) |
| Boards and electronics | As released | The same |
| New parts | None | Flex, shell, base, skin pad, charger nests, jig |
| Pod and ten pads, with the 15 % factory charge | $30.28 | $31.34 |

- **It makes the pod smaller, not cheaper.** The whole set would be $38.97 (₹3,702) with today's battery, against $40.02 (₹3,802).
- **Decide this before paying for moulds.** The shell changes with the battery, so doing it later means paying for the pod
  moulds twice.
- **Cell makers want volume.** We have seen minimums of 2,000 to 3,000 pieces, sometimes 10,000, plus a tooling fee nobody publishes. At 3,000 cells that is
  about $7,500 up front, even for 1,000 pods.
- **Next step:** the [quote request](cost/custom-cell-quote-request.md) is drafted, with the cell's shape and limits. It has not been sent.
- **Antenna first.** The shaped cell comes within 1.5 mm of the antenna, so it has to be simulated before anyone is paid.

## How to bring it down

1. **The optical sensor.** At $9.73 it is the biggest single cost. A direct quote from the maker or a distributor at 1,000 and 2,500 matters more than
   every small part put together.
2. **The motion chip.** A plainer one cost about $2.55 in November, but loses the bone-conduction channel.
3. **LCSC's China store (szlcsc).** On the three parts we could compare, it was roughly 10 to 30 % cheaper, tax included. LCSC supplies only about $2 of each
   pod's parts, so that saves well under $1 a pod.

Every part, quantity and price is in [`cost/atrium_cost_1000.csv`](cost/atrium_cost_1000.csv).
