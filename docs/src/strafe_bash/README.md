# strafe_bash

`strafe_bash` is an ASCII shoot-'em-up: a fast game where you move a plane,
dodge many bullets, and shoot automatically. It is written in Bash. It also
exercises the project's object system and tree. The game is about positioning,
timing, choosing a plane, and surviving bosses.

![strafe_bash gameplay](../images/strafe_bash.gif)

## Try strafe_bash

```bash
cd /path/to/qq_bash
./src/strafe_bash/strafe_bash.sh
./src/strafe_bash/strafe_bash.sh -t light
./src/strafe_bash/strafe_bash.sh -h
```

The default theme is `auto`; `-t` selects `dark`, `light`, or `auto`. The game
needs a real terminal and a UTF-8 locale.

## Basics

```text
1-4        choose a plane on the title screen
Enter/Space start with the selected plane
L          load a save while paused or from the title screen
WASD/HJKL  move
SPACE      use a bomb, after picking up one
P          pause or resume
Q          quit
S          save while paused
```

Mouse movement moves the plane; right-click uses a bomb. The pointer is drawn
two cells below the plane. Mouse capture is enabled during play, so terminal
text selection is unavailable until the game exits.

## Demos

![strafe_bash plane selection](../images/demos/strafe-plane-select.gif)

![strafe_bash boss phase](../images/demos/strafe-boss-phase.gif)

## Manual

- [Controls and mouse](controls.md)
- [Planes](planes.md)
- [Weapons, drops, and bosses](gameplay.md)
- [Save and load](save.md)
- [Terminal and compatibility notes](terminal.md)
