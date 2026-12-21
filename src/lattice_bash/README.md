English | [简体中文](README_CN.md)

# lattice_bash

A small tmux workbench written in Bash. It keeps a file tree and command palette
in the left pane and an ordinary interactive shell in the right pane.

[📚 Lattice documentation](https://qindapao.github.io/qq_bash/en/lattice/)

## Try Lattice

Requires Bash 4.4.23+ (Bash 5+ recommended) and `tmux`.

```bash
cd /path/to/qq_bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

The workbench opens two panes:

```text
left  : file tree + command palette
right : executor shell
```

## First keys

```text
:        open the command palette
/        search commands in the palette
Enter    send the selected command (parameterized commands open a form first)
@...     insert a command skeleton without executing it
Ctrl-t   pin the selected command to the top
R        reload the command list
Ctrl-g   quit (closes the session when Lattice owns it)
```

The file tree supplies `{{WB_DIR}}` and `{{WB_FILE}}` to commands. Registers
`{{WB_A}}`, `{{WB_B}}`, and `{{WB_C}}`, plus `{{WB_CLIP}}`, are available too.

For the full manual see:

- [Try Lattice](https://qindapao.github.io/qq_bash/en/lattice/start.html)
- [Keybindings](https://qindapao.github.io/qq_bash/en/lattice/keybindings.html)
- [Command palette](https://qindapao.github.io/qq_bash/en/lattice/palette.html)
- [Defining commands](https://qindapao.github.io/qq_bash/en/lattice/commands.html)
- [Parameters and placeholders](https://qindapao.github.io/qq_bash/en/lattice/parameters.html)
- [Configuration](https://qindapao.github.io/qq_bash/en/lattice/configuration.html)
- [Security and trust](https://qindapao.github.io/qq_bash/en/lattice/security.html)

Architecture, tradeoffs, and implementation notes remain in
[`DEVELOP.md`](DEVELOP.md).
