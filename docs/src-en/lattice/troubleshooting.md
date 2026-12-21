# Troubleshooting

## `tmux` is not found

Install tmux in the same environment as the shell that starts Lattice:

```bash
pacman -S --needed tmux       # MSYS2 UCRT64
brew install tmux             # macOS
```

## The file tree only shows `..`

The tree builds its listing with `find ... -printf`. That option is from GNU
findutils. If the tree has no entries, check the `find` command:

```bash
find . -maxdepth 1 -printf '%f\n'
```

On macOS, `brew install findutils` installs `gfind`. Make sure the `find` that
Lattice runs supports `-printf`, for example by putting GNU find first on
`PATH`.

## The editor does not open

Check the effective value and the executable:

```bash
tmux show-environment -g LATTICE_EDITOR
command -v gvim
```

`LATTICE_EDITOR` may be an absolute path or a command name. If it is a command
name, it must be found through the `PATH` Lattice runs with. An existing tmux
server keeps its global environment until you update it or restart the session.

`LATTICE_OPEN_CMD` is the launcher used only by the tree (Enter/double-click).
The executor's `Ctrl-b e` and click helpers use `LATTICE_EDITOR` directly and
ignore `LATTICE_OPEN_CMD`. The palette's `edit file` and `view file` commands use
`EDITOR` and `PAGER`; set those in a custom executor rc if you need them. Set
`LATTICE_OPEN_CMD` only when the tree opener needs
non-default arguments:

```bash
LATTICE_OPEN_CMD='gvim --remote-silent'
```

## No commands appear

- Confirm `--config` points at a file that exists. If it is missing, Lattice
  loads only one fallback command, `list directory`.
- Confirm the file defines `lattice_command`.
- Press `R` after editing `commands.user.conf`.
- Duplicates within the same layer are ignored and reported; a user command can
  intentionally replace a shipped command with the same name. Check Lattice's
  status or start output.

## A command is not sent

A command containing an unknown placeholder is rejected. Reserved context names
are `WB_ROOT`, `WB_DIR`, `WB_FILE`, `WB_CLIP`, `WB_A`, `WB_B`, and `WB_C`.
Use braces: `{{WB_DIR}}`. Do not combine multiple parameter declarations into
one argument.

## The workbench pane is too narrow

The TUI needs roughly 24 columns. Resize with tmux's native bindings; border
dragging is disabled by default because it can collapse the TUI before a resize
event arrives. See [Try Lattice](start.md).

## History contains sensitive values

History stores the final expanded command. A template using `{{WB_CLIP}}`
therefore stores the clipboard text. Clear or protect `history.tsv` if that
content is sensitive. Registers intentionally store full values.

## The terminal is left in a strange state

If a separate script or external program leaves the terminal modified, run:

```bash
reset
```

Lattice restores the terminal through its cleanup path on normal exit. If a
crash bypasses cleanup, use `reset` or a fresh terminal.
