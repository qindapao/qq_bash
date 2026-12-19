# Save and load

The game has a small save file. The default path is:

```text
./.strafe_save
```

`S` saves while paused. `L` loads while paused or from the title screen. Loading
starts a fresh wave.

The save records:

```text
score, HP, bombs, cleared boss count
chosen plane, active weapon slot, the five weapon classes
timers and state: t2..t5, mt, lanes, lanes_side, lt, shield, st
```

The timer fields are the higher-weapon timers (`t2`-`t5`), homing-missile timer
(`mt`), lane count/side and lane timer (`lanes`, `lanes_side`, `lt`), shield
timer (`shield`), and slow timer (`st`). The save is intentionally small. It
does not save the bullets currently on the screen.

Set `STRAFE_SAVE_FILE` to use a different save path. It is resolved relative to
the game's working directory, like the default `./.strafe_save`.

## Save file and portability

Run the game from the directory where you want `.strafe_save` to live, or keep
that file with your workspace. The path is relative to the game's working
directory. The file is hidden on Unix-like systems because its name begins with
a dot.

If you want to preserve a run before experimenting, copy the file while the game
is paused or after it exits. Do not edit it while the game is writing.
