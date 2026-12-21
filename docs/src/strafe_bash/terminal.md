# Terminal and compatibility notes

## Theme and options

```bash
./src/strafe_bash/strafe_bash.sh -t light
./src/strafe_bash/strafe_bash.sh --theme dark
./src/strafe_bash/strafe_bash.sh -h
```

The default `auto` theme follows `COLORFGBG`; without it, `auto` uses the dark
palette. `-h` lists the current options, controls, drops, weapons, and author.

`-d/--debug` enables class and mixin registration validation. Environment
variables mirror the options: `STRAFE_THEME`, `STRAFE_DEBUG`,
`STRAFE_INPUT_POLL`, and `STRAFE_ERRLOG`.

## Terminal requirements

- A real terminal with ANSI color support.
- A UTF-8-capable terminal is recommended for the frame characters; a UTF-8
  locale is not required.
- Mintty, MSYS2, Git Bash, and Linux terminals are the tested environments.
- A plain Windows console cannot report mouse input; keyboard controls still
  work there.
- WindTerm may report mouse clicks but not continuous movement; click-to-move
  can still work.

The game takes over the whole terminal using the alternate screen and restores
the previous terminal content when it exits. Mouse capture is active during play
and released while paused, so terminal selection is available while paused. It
is also off at game over and on quit.

## Runtime errors

Runtime errors go to:

```text
$STRAFE_ERRLOG
```

The default is `${TMPDIR:-/tmp}/strafe_bash.err` (usually
`/tmp/strafe_bash.err`). The log is truncated at each launch, so it contains only
the current run. On exit, the last lines are printed on the normal screen.

## Timing

Bash 5+ is recommended. Bash 4.4 has slower fallback timing but is still
playable.
