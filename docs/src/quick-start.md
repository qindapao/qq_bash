# Quick start

## Requirements

```text
Bash 4.4.23+ (Bash 5+ recommended)
tmux (for Lattice)
a UTF-8 terminal
```

The optional `gobolt` command is only needed for JSON helpers such as
`x_from_json` and `x_to_json`.

## Run Lattice

From the repository root:

```bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

Lattice starts a tmux session with two panes:

```text
left  : file tree + command palette
right : executor shell
```

Useful keys inside the workbench:

```text
:        open the command palette
/        search commands
Enter    send the selected command
@...     insert a command skeleton without executing it
Ctrl-t   pin or unpin a command
R        reload the command list
Ctrl-g   quit
```

For configuration, tmux integration, and the security model, see the
[Lattice user guide](lattice/README.md).

## Run the game

```bash
./src/strafe_bash/strafe_bash.sh
```

The game is designed for a real terminal. Use `Ctrl-C` to exit and see
`./src/strafe_bash/strafe_bash.sh -h` for options and controls.

## Next steps

- [Lattice user guide](lattice/README.md)
- The repository's developer documentation for architecture, performance, and
  testing details.
