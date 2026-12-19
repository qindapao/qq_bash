# Controls and mouse

## Keyboard

```text
1 / 2 / 3 / 4        choose a plane on the title screen
Enter / Space        start with the selected plane
L                    load a save from the title screen
W A S D              move up / left / down / right
H J K L              move left / down / up / right
Y U                  move up-left / up-right
B N                  move down-left / down-right
SPACE                use a bomb (requires a collected bomb)
P                    pause / resume
Q                    quit
S                    save while paused
L                    load while paused, or from the title screen
```

Firing is automatic. There is no fire key.

`H J K L` and `W A S D` are alternatives for the same movement set. When two
movement keys are held, diagonal movement is interpreted by the game loop.

## Mouse

```text
move inside terminal   move the plane
right-click            use a bomb
```

The pointer is drawn two cells below the plane so it does not cover the sprite.
Mouse capture is always on while playing. Consequently, terminal text selection
is unavailable until the game exits.

The mouse only works while the terminal window has focus and the pointer is
inside it. Without mouse support, keyboard movement, auto-fire, bombs, pause,
save, load, and quit still work.

## Terminal input

On Windows (MSYS2/Git Bash), waiting for a key can be slower than on Linux. The
game uses a small workaround there so input stays responsive. This is an
internal detail; the controls are the same on both systems.
