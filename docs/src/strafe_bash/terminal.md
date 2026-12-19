# Terminal and compatibility notes

## Theme and help

```bash
./src/strafe_bash/strafe_bash.sh -t light
./src/strafe_bash/strafe_bash.sh --theme dark
./src/strafe_bash/strafe_bash.sh -h
```

The default `auto` theme follows `COLORFGBG` and otherwise assumes a dark
terminal. `-h` prints options, controls, drops, weapons, and author.

## Terminal requirements

- A real terminal with ANSI color support.
- A UTF-8 locale for non-ASCII output.
- Mintty, MSYS2, Git Bash, or a Linux terminal are the tested environments.
- A plain Windows console cannot report mouse input; keyboard controls still
  work there.
- WindTerm may report mouse clicks but not continuous movement; click-to-move
  can still work.

The game takes over the whole terminal using the alternate screen and restores
the previous terminal content when it exits. Mouse capture is active while
playing, so terminal selection is not available until exit.

## Runtime errors

Runtime errors go to:

```text
$STRAFE_ERRLOG
```

The default is `${TMPDIR:-/tmp}/strafe_bash.err` (usually
`/tmp/strafe_bash.err`). On exit, the last lines are printed on
the normal screen, so a crash is readable after the alternate screen is gone.

## Timing

The game uses the fastest timer the shell provides. Bash 5+ has a built-in
high-resolution timer; Bash 4.4 uses slower fallback timers, so timing is less
smooth but the game is playable.
