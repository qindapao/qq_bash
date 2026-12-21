# Weapons, drops, and bosses

## Weapons

Slot 1 is the default `.` shot. The other four slots are weapon pickups:

| Pickup | Weapon | Duration |
|---|---|---|
| `\|` | Quantum Energy Weapon | 60 seconds |
| `#` | star | 50 seconds |
| `@` | at | 40 seconds |
| `$` | dollar | 30 seconds |

Picking one makes it the active weapon and clears the other weapon timers. When
its timer expires, the default `.` shot returns. Each tier currently has one
weapon class. Player and enemy bullets use different colors.

## Drops and words

Drops are single characters that can be collected:

```text
H    heal 3 HP (up to the plane's maximum)
b    bomb: clears enemy bullets/missiles and deals 20 damage
m    homing missiles for 45 seconds
L    extra bullet lane for 60 seconds (up to 4 extra lanes)
S    shield for 30 seconds
W    net: one upward-scanning wave
```

Collected `b` pickups add a bomb up to the limit. At five bombs, collecting
another `b` immediately detonates it without spending stock. `m` starts or
refreshes 45 seconds of automatic homing-missile fire, one missile about every
10 ticks, aimed at the nearest enemy. Falling words can be touched to collect
them for score.

`L` adds one extra bullet lane; a hit removes one. `W` starts a wave at the
bottom that sweeps upward, clears enemy bullets and missiles on each row it
crosses, and deals 30 damage to each enemy once. `S` raises a shield; its size
depends on the plane (see [Planes](planes.md)). A boss wave can strip it.

A `*` spark marks an impact, a shield block, or player damage.

## Bosses

The game has three bosses:

```text
Boss          classic boss, 180 HP, base score 5000
BossSpinner   spinning boss, 300 HP, base score 8000
SkullKing     compact boss, 600 HP, base score 20000
```

All bosses have four damage phases. SkullKing fires five volleys, each with an
8-bullet downward row plus 7 radial bullets (15 total), then rests for about 2.7
seconds. Its spawn chance is about two-thirds that of each other boss. At most
one boss is on screen at a time. A boss death drops one random pickup: a weapon,
heal, bomb, missiles, extra lane, shield, or net.

Boss scores are multiplied by the plane's score percentage, and a boss kill
also gives the fixed +2000 bonus below.

A boss gains one effect when it spawns and one when it enters a new damage
phase. It can hold at most two; when the cap is reached, adding another removes
a random older effect. Some effects expire on their own. At each phase change
the boss becomes invulnerable for 3 seconds and turns cyan. The possible effects
are invulnerability, self-heal, homing missiles, a scanning red wave, and a slow
effect on the player. Active effects appear as short labels on the boss HP row.

## Clear and boss bonuses

Clearing the field after at least 30 seconds without an enemy escaping off the
bottom shows `YOU ARE AN ACE FIGHTER PILOT! +1000`. The ace bonus has a 60-second
cooldown and cannot stack while one is showing. Killing a boss shows
`<BOSS NAME> WAS KILLED BY YOU! +2000`. Both show the large ASCII-art
`EXCELLENT!` overlay. These bonuses are fixed and are not reduced by the Hornet
score multiplier.
