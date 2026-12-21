# Try Lattice

![Lattice command palette and executor in a real project directory](../../images/lattice_2.png)


## Requirements and launch

```bash
cd /path/to/qq_bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

Run the launcher outside tmux to create a session. Inside an existing tmux
session, plain `lattice.sh` runs the TUI in the current pane instead of creating
a nested session. Use a separate terminal, or `--tui` for an existing split,
when you want that behavior.

The session has two panes: the Lattice TUI (file tree and command palette) on the
left and the executor shell on the right.

The right pane is the executor. Lattice marks it as the executor instead of
relying on pane order, so resizing or splitting panes does not change which pane
receives commands. It is a new Bash process with its own rc file, not your
current shell. It does not read `~/.bashrc`; starting Lattice from an interactive
shell does not carry aliases, functions, shell options, or non-exported variables
into the executor. Exported environment variables may be inherited, but do not
rely on that for shell setup.

To add your own startup to the executor, create a custom rc and point
`LATTICE_EXECUTOR_RC` at it; see
[Configuration](configuration.md#executor-startup). The default rc only sets the
prompt, enables bracketed paste, and defines `eg`.

## Launch options

```text
lattice.sh --root DIR       project root shown in the tree
lattice.sh --session NAME   use a specific tmux session name
lattice.sh --config FILE    use a specific command configuration
lattice.sh --tui            run the TUI inside an existing tmux pane
lattice.sh --no-tmux        run the TUI without looking for an executor
lattice.sh --list-commands  print configured commands
lattice.sh --print-command NAME print one expanded command
lattice.sh --version        print the Lattice version
lattice.sh --machine-id     print this machine's ID and config paths
lattice.sh --help           show usage
```

`--tui` starts only the TUI inside an existing tmux pane and does not create a
split. If no executor exists, sending a command reports an error.

A launcher function can keep user state on a portable USB stick:

```bash
lattice() {
    local root=${1:-$PWD}
    local usb=${LATTICE_USB:-$HOME/qq_bash-usb}
    local session="lattice-$(date +%s)"
    [[ -d "$usb" ]] || return 1
    mkdir -p "$usb/.lattice/env.d" || return 1
    [[ -f "$usb/.lattice/commands.conf" ]] || \
        cp /path/to/qq_bash/src/lattice_bash/config/commands.conf \
           "$usb/.lattice/commands.conf" || return 1
    LATTICE_STATE_DIR="$usb/.lattice" \
    LATTICE_CONFIG="$usb/.lattice/commands.conf" \
        /path/to/qq_bash/src/lattice_bash/lattice.sh \
        --root "$root" --session "$session"
}
```

The launcher function does not change your current directory; the launcher finds
its own program files. A fixed alias can reuse a named session; the function
above creates a new session each time. Running the launcher inside an existing
tmux pane starts the TUI there instead of creating a new session; run it from a
separate terminal if you want an independent session.

## Leaving

```text
Ctrl-g   close the Lattice session that it owns
Ctrl-b d detach from tmux; the session remains
```

The launcher is designed so each invocation can have its own session. A fixed
alias that launches the same named session is useful when you want to reattach
to one workbench instead of opening another.

## Resizing

Lattice sets the initial split to about 30% of the window and enforces a
24-column minimum. Other size changes use tmux's native bindings:

```text
Ctrl-b Ctrl-Left/Right   resize by 1 column
Ctrl-b Alt-Left/Right    resize by 5 columns
Ctrl-b z                 zoom pane (asks y/n)
Ctrl-b Space             cycle layouts
```

Border dragging with the mouse is disabled at startup. A hard drag can shrink
the TUI below its minimum width before the next resize event arrives. Enable it
only if you accept that risk:

```bash
tmux bind -n MouseDrag1Border resize-pane -M
```

## Requirements and failures

- `tmux` must be executable.
- The terminal should use a UTF-8 locale.
- The editor opener and file manager are platform helpers; a missing editor does
  not affect command sending.
- If the TUI is started without an executor pane, sending a command reports an
  error. Start the workbench from the launcher, not inside an arbitrary split.
