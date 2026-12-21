# Controls and mouse

## Keyboard

```text
1 / 2 / 3 / 4        choose a plane on the title screen
Enter / Space        start with the selected plane
L                    load a save from the title screen (when a save exists)
W A S D              move up / left / down / right
H J K L              move left / down / up / right
Y U                  move up-left / up-right
B N                  move down-left / down-right
SPACE                use a bomb (requires a collected bomb)
P                    pause / resume
Q                    quit
S                    save while paused
L                    load while paused
```

Game over: `Enter` retries; `Q` quits.

Firing is automatic. There is no fire key.

`H J K L` and `W A S D` are alternatives for the same movement set. Use
`Y/U/B/N` for diagonals; holding two direction keys is not a held-key feature.

## Mouse

```text
move inside terminal   move the plane
left-click / drag      move the plane
right-click            use a held bomb
```

The pointer is drawn two cells below the plane so it does not cover the sprite.
Mouse capture is active during play and released while paused, so terminal text
selection is available while paused. It is also off at game over and on quit.

The mouse only works while the terminal window has focus and the pointer is
inside it. Without mouse support, keyboard movement, auto-fire, bombs, pause,
save, load, and quit still work.
