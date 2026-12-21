# Keybindings

Lattice has two kinds of keys: keys handled by the Bash TUI in the left pane,
and tmux prefix bindings that work from any pane. The TUI keys are deliberately
small and mostly follow the conventions of `less`, `vim`, and a file tree.

## Tree pane

```text
j/k, Up/Down     move the selection
Home/End         first/last entry
Enter            enter a directory or open a file
h, Backspace     parent directory
r                refresh the tree
.                toggle hidden files
o                open the selected directory in the file manager (a file opens its parent)
y                copy the selected path to the clipboard
@a/@b/@c         store the selected path in register A/B/C
:                open the command palette
/                search the tree
H                command history
Ctrl-r           recent commands
R                reload commands.conf
?                help
Ctrl-g           quit (closes the session when Lattice owns it)
```

In the tree, plain `q` is intentionally disabled: `q` is too easy to hit by
accident, so `Ctrl-g` is the explicit quit key.

## Command palette and history

```text
Enter            send the selected command; commands with parameters open a form first
p                preview the selected command
Esc              leave the current list/form
/                search commands
Alt-Up/Down      move a command in the palette order
Ctrl-t           pin the selected command to the top
D                disable the selected command (type y to confirm)
@name            insert a command skeleton without executing it
R                reload commands.conf
```

A command whose name starts with `@` is insert-only. Lattice pastes it into the
executor without pressing Enter and moves focus there. This is a guard against
an accidental submission, not a sandbox: a user can still press Enter, and a
command without `@` still runs when sent with Enter. Raw `[{NAME}]` placeholders
also force insert-only mode. See [Security and trust](security.md) for the exact
trust model.

## tmux prefix bindings

Lattice keeps the normal tmux prefix, so the following combinations start with
`Ctrl-b` and work from any pane:

```text
Ctrl-b a/b/c     store the system clipboard in register A/B/C
Ctrl-b v         refresh the clipboard status preview only
Ctrl-b e         open the tmux buffer as a file[:line] or directory
Ctrl-b z         zoom the pane (asks for confirmation)
Ctrl-b x         close the pane; protected for the TUI and executor
Ctrl-b d         detach; the session remains
```

`Ctrl-b c` is overridden to store register C. The binding is server-wide and is
not restored on exit, so it remains until you run
`tmux bind -T prefix c new-window` or restart the tmux server. The
[tmux integration](tmux.md) page lists the other persistent tmux changes.

## Why the keys look like this

- `j/k` and the arrow keys are both accepted so the tree and palette work with
  either a vi or a terminal-navigation habit. `Home`/`End` and `Ctrl-n/p` cover
  the other common navigation style.
- `Ctrl-b` is left as the tmux prefix. Lattice does not introduce a second
  prefix; it adds a few prefix bindings for registers, the editor opener,
  zooming, and protected closing, and documents the tmux bindings it overrides.
- `Enter` sends the selected ordinary command; `p` opens a preview first. `@`
  commands and raw placeholders are inserted for review instead of being sent.
- `@` marks the two "attach something" actions in the UI: a register target in
  the tree and an insert-only command skeleton in the palette.
- Plain `q` is disabled in the tree because it is an easy accidental exit;
  `Ctrl-g` is the explicit close key shown in the help overlay. tmux's own
  detach and kill bindings still apply.

## Where to change them

There is no separate keymap file. The keys are implemented in the source and
documented in the help overlay:

```text
src/lattice_bash/ui/event.sh     TUI key handlers
src/lattice_bash/ui/render.sh    help overlay and footer text
src/lattice_bash/cmd/tmux.sh     tmux prefix and mouse bindings
src/lattice_bash/config/commands.conf
                                  built-in commands and @ skeletons
```

In `event.sh`, the main handlers are `lattice_handle_tree_key`,
`lattice_handle_commands_key`, `lattice_handle_history_key`,
`lattice_handle_form_key`, and `lattice_handle_key`. The tmux prefix and mouse
bindings are installed by `lattice_tmux_mouse_on`.

When you change a key, update the matching line in `lattice_render_help` (and
the footer, if it mentions the key) so pressing `?` still tells the truth.
Restart the Lattice session after changing TUI or tmux bindings; `R` reloads
commands only. Defining an `@` command in `commands.user.conf` changes the
palette's insert-only behavior, not the keymap.
