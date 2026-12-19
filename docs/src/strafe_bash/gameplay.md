# Weapons, drops, and bosses

## Weapons

There are five bullet slots. Slot 1 is the default `.` shot. Higher slots use
the Quantum Energy Weapon `|`, star `#`, at `@`, and dollar `$` bullets. Each
slot currently has one weapon; the game can pick among several weapons for a
slot if more are added later.

Player bullets and enemy bullets use different colors so you can tell them
apart.

## Drops and words

Drops are single characters that can be collected:

```text
H    heal 3 HP (up to the plane's maximum)
b    bomb
m    homing missiles for 45 seconds
L    side lane for 60 seconds (up to 4 lanes)
S    shield
W    net: one upward scanning wave
```

Collected `b` pickups add a bomb up to the limit. At five bombs, collecting
another `b` immediately detonates it without spending stock. `m` starts or
refreshes 45 seconds of automatic homing-missile fire, one missile about every
10 ticks, aimed at the nearest enemy. Falling words can be touched to collect
them for score.

`L` adds a side bullet lane. You can have up to four; the lane timer is 60
seconds. `W` immediately fires an upward scanning wave that clears enemy bullets
in its row and damages enemies. `S` raises a shield.

A shield expands with the plane's width and clears enemy bullets over its area.
A `*` spark marks an impact, a shield block, or player damage.

## Bosses

The game has three bosses:

```text
Boss          classic boss, 180 HP
BossSpinner   spinning boss, 300 HP
SkullKing     compact boss, 600 HP, four damage phases
```

SkullKing fires five volleys, each with an 8-bullet downward row plus 7 radial
bullets (15 total), then rests for about 2.7 seconds. Its spawn chance is about
two-thirds that of each other boss. At most one boss is on screen at a time.

A boss gains one temporary effect when it spawns and one when it enters a new
damage phase; it can hold at most two effects. At each phase change it becomes
invulnerable for 3 seconds and turns cyan. The possible effects are
invulnerability, self-heal, homing missiles, a scanning red wave, or a slow
effect on the player. The active effects appear as short labels on the boss HP
row.

## Clear and boss bonuses

Clearing the field after at least 30 seconds without an enemy escaping off the
bottom shows `YOU ARE AN ACE FIGHTER PILOT! +1000`. The ace bonus has a
60-second cooldown and cannot stack while one is showing. Killing a boss shows
`<BOSS NAME> WAS KILLED BY YOU! +2000`. Both show the large ASCII-art
`EXCELLENT!` overlay. These bonuses are fixed and are not reduced by the Hornet
score multiplier.
