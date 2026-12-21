# Save and load

The game has a small save file. The default path is:

```text
./.strafe_save
```

`S` saves while paused. `L` loads while paused, or from the title screen when a
save exists.

The save records the plane, score, HP, bombs, boss kills, active weapon and
weapon classes, remaining weapon/missile/lane/shield timers, lane side, and
whether the shield is active. The slow effect is not saved.

Loading starts a fresh wave. It restores the saved player values, but on-screen
bullets, enemies, drops, and words, the player position, elapsed time, and the
KILLS counter reset. The save format accepts only `v1.x.y` versions.

Set `STRAFE_SAVE_FILE` to use a different save path. It is resolved relative to
the game's working directory, like the default `./.strafe_save`.

## Save file and portability

Run the game from the directory where you want `.strafe_save` to live, or keep
that file with your workspace. The path is relative to the game's working
directory. The file is hidden on Unix-like systems because its name begins with
a dot.

If you want to preserve a run before experimenting, copy the file while the game
is paused or after it exits. Do not edit it while the game is writing.
