# tmux integration

Lattice runs inside a normal tmux session. The left pane is the Bash TUI; the
right pane is a Bash shell started with Lattice's own rc file. Lattice uses the
existing tmux server and adds a few `Ctrl-b` key combinations for its own
actions.

## Focus and copy mode

The right pane is the executor. Focus it with `Ctrl-b` then an arrow key (or
`Ctrl-b o`) and type normally. Lattice's single-key TUI shortcuts only apply
while the left pane is active. The `Ctrl-b` bindings below work from any pane.

For copy mode:

```text
Ctrl-b [        enter copy mode
arrows/PgUp     move
Space           start selection
Enter           copy
Ctrl-b ]        paste inside tmux
q               leave copy mode
```

Mouse selection and wheel scrolling are enabled by `set -g mouse on`. A normal
left-drag in the right pane selects text and writes it to the system clipboard
when `clip.exe`, `pbcopy`, `wl-copy`, or `xclip` is available. The selection also
stays in tmux's buffer.

## What Lattice changes in tmux

Lattice uses the existing tmux server and changes server-wide settings:

```text
mouse on, set-clipboard on
environment variables LATTICE_HOME, LATTICE_STATE_DIR, LATTICE_EDITOR
prefix bindings a/b/c, v, e, z, x
Alt-left and Ctrl-left mouse bindings
copy-mode MouseDragEnd1Pane binding
global MouseDrag1Border and DoubleClick1Pane unbound
```

These server-wide changes are not restored when Lattice exits. Status settings
are restored. For example, after Lattice has run, `Ctrl-b c` still goes to
register C instead of opening a new window. Restore that binding if you need it:

```bash
tmux bind -T prefix c new-window
```

See [Keybindings](keybindings.md) for the complete list. Start Lattice in a
separate tmux server if you need the server's normal bindings unchanged.

## Open a file or directory from the executor

With a line in the tmux buffer:

```text
Ctrl-b e        open the last buffer as file[:line] or directory
Ctrl-b ]        paste the last buffer
```

`Ctrl-b e` reads the tmux buffer. It trims the text, strips common color codes,
and looks for the last token that looks like `path:line`. If there is no such
token, it treats the whole buffer as one file or directory path. It opens the
path in the editor, or an existing directory in the file manager. Only existing
paths are acted on. See [Opening files and editors](editors.md) for the
difference between the tree and executor paths, and for
`LATTICE_EDITOR`/`LATTICE_OPEN_CMD` behavior.

For a line already visible, Alt + left click (or Ctrl + left click as a fallback)
uses a different parser: it scans the clicked line token by token and uses the
first existing path.

## Splitting the executor

From the executor shell:

```bash
tmux split-window -v -c "$PWD"   # top/bottom
tmux split-window -h -c "$PWD"   # left/right
```

New splits are not tagged as the Lattice executor. Commands from the TUI still
go to the original executor; the new pane is for manual work.

## Closing and protecting panes

`Ctrl-b x` is guarded for the TUI pane and the original executor:

```text
Ctrl-b x on TUI or executor -> message, pane is not closed
Ctrl-b x on a split         -> normal confirmation
```

`Ctrl-b z` is zoom, not close, and asks for confirmation. `Ctrl-b &` kills the
whole window and is intentionally not guarded. `exit` in the executor still
closes that pane; Lattice cannot intercept the shell's exit without replacing
the user's shell behavior.

## Running over SSH

The preferred deployment is to run Lattice remotely:

```text
local terminal -> ssh -> remote tmux -> Lattice TUI + executor
```

Running `ssh` inside the executor is possible, but context values are expanded
locally. `WB_DIR`, `WB_FILE`, `WB_A`/`B`/`C`, and `WB_CLIP` are local values, and
`LATTICE_OPEN_CMD` is a local editor path. Commands such as `pwd` and `git
status` work, while path-based diffs or opening files usually fail remotely.
The remote shell also needs bracketed paste enabled; otherwise paste brackets can
appear as literal text.
