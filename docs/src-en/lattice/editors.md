# Opening files and editors

There are several ways to open a file, and they do not all use the same editor
setting. This page describes the actual modes.

## Tree pane: Enter / double-click

In the file tree, selecting a file and pressing Enter (or double-clicking it)
sends the editor command to the **executor pane**. This path uses
`LATTICE_OPEN_CMD`.

```text
tree Enter / double-click file
    -> LATTICE_OPEN_CMD {{WB_FILE}}
    -> sent to the executor shell
```

`LATTICE_OPEN_CMD` is derived from `LATTICE_EDITOR` unless you set it
explicitly:

```text
vim / vim.exe       -> <editor>
gvim / gvim.exe     -> <editor> --remote-silent
```

If the editor is a terminal editor, it runs in the executor pane.

The tree's `o` command is different: it opens the selected directory in the
platform's file manager, or the containing directory when a file is selected. It
is not an editor action. Enter on a directory navigates into it in the tree; `o`
opens it externally.

![Lattice file tree opens a file](../../images/demos/lattice-tree-open-file.gif)

![Lattice file tree opens a directory](../../images/demos/lattice-tree-open-directory.gif)

## Executor pane: copy mode / Ctrl-b e

For a line selected in the executor or placed in the tmux buffer:

```text
Ctrl-b e
```

This runs the Lattice editor helper, not a command sent through the normal
palette:

```text
file[:line] -> LATTICE_EDITOR
directory   -> system file manager
```

The executor has no `o` key; the directory path is handled by the same
`open-selection.sh` helper after `Ctrl-b e` or a click.

For `gvim`/`gvim.exe`, the helper adds `--remote-silent`, starts it with
`+LINE`, and detaches the GUI. For a terminal editor such as `vim`, the helper
sends `editor +LINE file` to the executor pane so the terminal editor can take
over that pane.

The executor helper uses `open-selection.sh`. It trims the buffer, strips common
color codes, and opens the last token that looks like `path:line`; if no such
token exists, it treats the whole buffer as one file or directory path. Only
existing paths are acted on.

Alt+left-click / Ctrl+left-click uses `open-line.sh`. That parser scans
whitespace-separated tokens on the clicked line and uses the first existing
path; `path:line` opens at that line. You can therefore open a visible line
without first selecting it.

There is no dedicated `o` shortcut in the executor, but the helper supports an
existing directory: `Ctrl-b e` on a directory buffer or Alt+click on a visible
directory opens it in the system file manager. The executor path is therefore
different from the tree's direct `o` key, not a file-only operation.

![Lattice executor opens a path:line](../../images/demos/lattice-executor-open-buffer.gif)

![Lattice executor opens a directory](../../images/demos/lattice-executor-open-directory.gif)

![Lattice executor click opens a path:line](../../images/demos/lattice-executor-click-line.gif)

## Command palette: “edit file” and “view file”

The shipped “edit file” command is an ordinary command template:

```bash
lattice_command 'edit file' 'file' 'pane' '${EDITOR:-vi} {{WB_FILE}}'
```

It uses the executor's `EDITOR` and `PAGER` variables, not `LATTICE_EDITOR`.
If your workflow needs a GUI editor, define a command using the same launcher
you want, or use the tree/executor opening paths above.

## Environment variables

### Lattice editor settings

```text
LATTICE_EDITOR       editor name or absolute path
LATTICE_OPEN_CMD     advanced full launcher used by the tree
```

`LATTICE_EDITOR` is auto-detected in this order when unset:

```text
vim, vim.exe, gvim, gvim.exe
```

The first executable on the `PATH` Lattice runs with wins. `LATTICE_OPEN_CMD`, if not
set explicitly, is generated from that editor; only `gvim`/`gvim.exe` receive
`--remote-silent`. There is no built-in machine-specific absolute editor path.

If the selected opener is not executable, the tree/executor helper reports an
error instead of trying another editor. If the editor cannot be found after
restarting or changing configuration, check the effective tmux environment:

```bash
tmux show-environment -g LATTICE_EDITOR
command -v gvim
```

### Standard `EDITOR` and `PAGER`

`EDITOR` and `PAGER` are ordinary shell variables, not Lattice settings. Lattice
does not use them to open files from the tree or from the executor.

They are used only when the executor runs the built-in command templates:

```bash
# commands.conf
lattice_command 'edit file' 'file' 'pane' '${EDITOR:-vi} {{WB_FILE}}'
lattice_command 'view file' 'file' 'pane' '${PAGER:-less} {{WB_FILE}}'
```

Therefore:

- `EDITOR` is used for the palette's `edit file` command, and `PAGER` for
  `view file`.
- If unset, those commands use `vi` and `less`.
- The variables are read in the **executor shell** when the command runs. They
  are not read by Lattice itself and are not the same as `LATTICE_EDITOR`.
- Setting `LATTICE_EDITOR` does not change `edit file`; setting `EDITOR` does not
  change the tree's Enter action or the executor's `eg` helper.

To make them available in the executor, export them from a custom executor rc.
Use `LATTICE_EXECUTOR_RC` from `env.conf`:

```bash
# ~/.lattice/env.conf
LATTICE_EXECUTOR_RC="$HOME/.lattice/executor.rc"
```

```bash
# ~/.lattice/executor.rc

# Keep the built-in prompt and bracketed paste.
. /path/to/qq_bash/src/lattice_bash/executor/rc.sh

export EDITOR=vim
export PAGER=less
# . "$HOME/.bashrc"
```

The executor does not read `~/.bashrc` by default, so exporting `EDITOR` or
`PAGER` there is not enough. Do not rely on `env.conf` to set them either:
Lattice does not forward arbitrary variables to the executor. See
[Configuration](configuration.md#executor-startup) for the executor startup
rules.

Configuration precedence is documented in
[Configuration](configuration.md). A value in `env.conf` or
a machine env file is persistent; a one-command environment prefix wins for that
command only.
