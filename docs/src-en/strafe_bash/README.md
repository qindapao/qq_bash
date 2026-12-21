# strafe_bash

`strafe_bash` is an ASCII shoot-'em-up: a fast game where you move a plane,
dodge many bullets, and shoot automatically. It is written in Bash. The game is
about positioning, timing, choosing a plane, and surviving bosses.

![strafe_bash gameplay](../../images/strafe_bash.gif)

## Try strafe_bash

```bash
cd /path/to/qq_bash
./src/strafe_bash/strafe_bash.sh
./src/strafe_bash/strafe_bash.sh -t light
./src/strafe_bash/strafe_bash.sh -h
```

The default theme is `auto`; `-t` selects `dark`, `light`, or `auto`. Run the
script with `-h` for all options and controls. The game needs a real terminal;
a UTF-8-capable terminal is recommended for the frame characters.

## Basics

```text
1-4        choose a plane on the title screen
Enter/Space start with the selected plane
L          load a save while paused, or from the title screen when a save exists
WASD/HJKL  move
Y/U/B/N    diagonal movement
SPACE      use a bomb, after picking up one
P          pause or resume
Q          quit
S          save while paused
```

At game over, Enter retries and Q quits. Mouse movement moves the plane;
left-click/drag also moves it, and right-click uses a held bomb. The pointer is
drawn two cells below the plane. Mouse capture is active during play and released
while paused, so terminal selection is available while paused.

## Demos

![strafe_bash plane selection](../../images/demos/strafe-plane-select.gif)

![strafe_bash boss phase](../../images/demos/strafe-boss-phase.gif)

## Manual

- [Controls and mouse](controls.md)
- [Planes](planes.md)
- [Weapons, drops, and bosses](gameplay.md)
- [Save and load](save.md)
- [Terminal and compatibility notes](terminal.md)
