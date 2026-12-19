# Lattice

Lattice is a small tmux workbench made from Bash. It provides a file tree and a
command palette on the left, and a normal interactive shell in the right pane.
Commands can be sent to that shell, while selected paths provide context for
commands.

## Start

Run it from the repository root:

```bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

The workbench requires Bash 5+ and `tmux`.

## First steps

```text
:        open the command palette
/        search commands
Enter    send the selected command
@...     insert a command skeleton without executing it
Ctrl-t   pin or unpin a command
R        reload the command list
Ctrl-g   quit
```

The file tree is used to select a directory or file. Enter on a file opens it
with `LATTICE_OPEN_CMD`; `o` opens the selected directory with the platform's
file manager.

## Configuration and development

The full Lattice manual is currently maintained in
[src/lattice_bash/README.md](https://github.com/qindapao/qq_bash/blob/main/src/lattice_bash/README.md).
Architecture and design notes are in
[src/lattice_bash/DEVELOP.md](https://github.com/qindapao/qq_bash/blob/main/src/lattice_bash/DEVELOP.md).
