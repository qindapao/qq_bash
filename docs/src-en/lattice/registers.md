# Registers and clipboard

A register is a named container for one string. Lattice has three:

```text
WB_A    register A
WB_B    register B
WB_C    register C
```

Registers are not environment variables. You do not set them in `env.conf`;
you fill them with keys while Lattice is running. Commands read them with
`{{WB_A}}`, `{{WB_B}}`, and `{{WB_C}}`.

## Where the value comes from

| What you have | What to press | Where |
|---|---|---|
| A file or directory selected in the tree | `@` then `a`, `b`, or `c` | tree pane |
| A path or value already on the system clipboard | `Ctrl-b` then `a`, `b`, or `c` | any pane |
| A path you want to put on the clipboard first | `y`, then later `Ctrl-b a/b/c` | tree, then any pane |

### Fill directly from the tree

1. Move the tree cursor to a file or directory.
2. Press and release `@`. The status line asks for `a`, `b`, or `c`.
3. Press `a` for register A, `b` for B, or `c` for C.

The selected **full path** is stored in that register. The tree must have focus.

```text
select src/bashlib/x.sh     @ then a     WB_A = /absolute/path/to/qq_bash/src/bashlib/x.sh
select src/bashlib/xo.sh    @ then b     WB_B = /absolute/path/to/qq_bash/src/bashlib/xo.sh
```

### Fill from the system clipboard

1. Put the text on the system clipboard. In the tree, `y` copies the selected
   path to the clipboard. In any other application, copy the text normally.
2. Press and release `Ctrl-b`, then press `a`, `b`, or `c`. The binding works
   from any pane or session on the tmux server.

```text
copy /path/to/qq_bash/src/bashlib/x.sh   Ctrl-b a   WB_A = /path/to/qq_bash/src/bashlib/x.sh
copy /path/to/qq_bash/src/bashlib/xo.sh  Ctrl-b b   WB_B = /path/to/qq_bash/src/bashlib/xo.sh
```

`Ctrl-b a/b/c` reads the **system clipboard**, not the current executor line and
not the selected tree row. To use a path that is only visible on an executor
line, copy that text to the system clipboard first, then press `Ctrl-b a/b/c`.

Lattice binds `Ctrl-b c` server-wide. It overrides the usual new-window binding
for every session on that tmux server while the binding exists, not just inside
the executor. See [tmux integration](tmux.md) for restoring it.

If the clipboard is empty, the register becomes empty. If reading the clipboard
fails, the command exits and leaves the old register value unchanged.

## Verify and preview

`Ctrl-b v` refreshes only the clipboard preview in the status area. A/B/C are
shown from the saved register files. Preview values longer than ten characters show
only the last ten characters, prefixed with `...`.

Registers store their full values, even though the status preview is short.
They are kept in the state directory as:

```text
wb-register-A
wb-register-B
wb-register-C
```

They therefore survive a Lattice restart until you overwrite them. There is no
separate "clear register" key; fill it with a new value to replace it. The
command history also stores the fully expanded command, so a register value
that is sensitive can appear in history.

## Use a register in a command

```bash
lattice_command 'diff A B' 'dir' 'pane' 'diff -u {{WB_A}} {{WB_B}}'
lattice_command 'diff3 A B C' 'dir' 'pane' 'diff3 {{WB_A}} {{WB_B}} {{WB_C}}'
```

After filling A and B:

1. Open the command palette.
2. Select `diff A B`. This command is defined in the optional
   `commands.user.example.conf`; add it to `commands.user.conf` first if your
   palette does not show it.
3. The command uses the two saved full paths immediately.

## Clipboard placeholder

`{{WB_CLIP}}` is different from a register. It reads the current system
clipboard when the command is formed; it does not copy the clipboard into a
register.

```text
{{WB_CLIP}}    current system clipboard; read on demand
{{WB_A}}       saved register A
```

The clipboard preview cache is `wb-clip`. It stores only a short preview; the
full clipboard is read on demand for `{{WB_CLIP}}`. Copying the same text into
the clipboard and pressing `Ctrl-b v` only refreshes that preview; it does not
change A, B, or C.

## A complete example

1. In the tree, select `src/bashlib/x.sh` and press `@a`.
2. Still in the tree, select `src/bashlib/xo.sh` and press `@b`.
3. Open the palette with `:` and run `diff A B`.

The resulting command is:

```text
diff -u /absolute/path/to/qq_bash/src/bashlib/x.sh /absolute/path/to/qq_bash/src/bashlib/xo.sh
```

To fill the same registers when the paths are already on the clipboard, use
`Ctrl-b a` and `Ctrl-b b` from any pane instead.

## Security boundary

Register and clipboard values are runtime data, not settings. Do not put them in
`env.conf`. Do not use `$WB_A`, `$WB_B`, `$WB_C`, or `$WB_CLIP` in a command
template; use the braces shown above so Lattice can quote them correctly.
