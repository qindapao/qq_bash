# Planes

Choose a plane with `1` through `4` on the title screen. The planes differ in HP,
score multiplier, bullet speed, and/or fire interval.

| # | Plane | HP | Trait |
|---|---|---:|---|
| 1 | Bee | 20 | Balanced; no penalty |
| 2 | Hornet | 30 | Armored; kills and words give 60% score |
| 3 | Eagle-1 | 15 | All bullets fire one tick faster; non-quantum bullets get +1 speed; the Quantum Energy Weapon keeps its own speed |
| 4 | Il-2 Sturmovik | 40 | Heavy armor; all bullets -1 speed |

## Shield and damage

Shield size depends on the plane: Bee uses 7×3 cells; Hornet, Eagle-1, and Il-2
use 9×3. A shield lasts 30 seconds. Without a shield, damage is centered on the
first row of the plane.

After taking a hit, the player enters a short blink/invulnerability window.
The Il-2 blinks for 4 seconds; the other planes blink for 3 seconds. A boss wave
can strip the shield when it deals damage.

## Il-2 ramming

While blinking, the Il-2 can fly into an enemy to deal 5 damage, subject to a
short cooldown. Fly into an enemy after being hit, then reposition before the
blink ends.

## Score

The Hornet's 60% score penalty applies to kills and words. The fixed clear and
boss bonuses are not reduced by it.
