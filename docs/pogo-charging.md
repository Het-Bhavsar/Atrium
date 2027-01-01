# Charging the first pods with pogo pins

**For now, the first pods are charged with two spring-loaded (pogo) pins in a simple fixture.** The charging case comes later:
its boards are made, but its own pogo pins are still to be chosen (O-40 in [open-items.md](open-items.md)).

**Status, 1 January 2027.** Decided, not tried yet. No pod has a cell so far, and the pin is still to be picked (O-67).

![Two pogo pins on the pod's VIN and GND contacts, fed by a 5 V bench supply](images/flashing/pogo_charging.png)

## The fixture

Use the [programming jig](../mechanical/programming-jig/): print
[`programming_jig.stl`](../mechanical/programming-jig/STL/programming_jig.stl). Its nest holds the pod, and its four holes sit
under the contacts, so the same jig charges and flashes. **If you downloaded the jig before 1 January 2027, get it again:** the old nest was
0.1 mm tighter all round, too tight for a filament print.

| Job | Pins to fit |
|---|---|
| Charge | 2: VIN and GND |
| Charge and flash | 4: VIN, GND, SWDIO, SWDCLK |

## The pins

| | Needed | Why |
|---|---|---|
| Force | **0.3 N or less each**, at the height you use it | At 0.3 N on four pins the steel behind the contacts is at 74 % of its yield stress, so about 0.4 N is the limit ([mech_stiffness.md](../hardware/simulation/mech_stiffness.md)). Many test probes push harder: check the data sheet |
| Tip | Round or flat, Ø0.7 mm or less | The holes in the base are Ø1.2 mm. A sharp tip scratches the gold |
| Body | Under Ø2 mm | VIN and GND are 2.2 mm apart |
| Jig hole | Ø1.7 mm as drawn | Change it to fit the pin you buy |

## Charge a pod

1. **Flash the pod first** ([guide](getting-started-nordic.md)). The firmware sets the charge current to 15 mA and watches the
   cell's temperature. What the charger does without firmware has not been checked.
2. Take the skin pad off: it covers the contacts.
3. Set the supply to **5.0 V, never above 5.25 V**, with a **50 mA** limit. Check the voltage and the polarity at the pins with a
   meter. **VIN is the middle contact** of the three in a row; GND is on either side, so the pod can sit either way round.
4. Supply off. Put the pod in the nest and hold it down lightly. Supply on.
5. The app shows that the pod is charging. Expect about 15 mA into the cell, plus what the pod itself uses.
6. A full charge takes about 2 hours in simulation ([charge.md](../hardware/simulation/charge.md)).

**Safety.** Stay with the first charges. Stop if the cell gets warm, smells or swells. Don't wear the pod while it charges, and
don't feed VIN from a source without a current limit.
