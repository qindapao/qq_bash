# Lattice

Lattice is a tmux workbench that keeps a file tree, a command palette, and a
Bash shell in one session. It is aimed at the command you almost remember: save
it once, find it later, add file or directory context, and send it to the right
pane.

![Lattice command palette and executor in a real project directory](../../images/lattice_2.png)

## What it is not

Lattice is not a full terminal emulator, a file manager with previews, or a
plugin platform. The file tree exists to provide context for commands and to
insert paths. The executor is a Bash shell started by Lattice with its own rc
file.

## Words used in this guide

| Word | Meaning |
|---|---|
| command | a shell command shown in the palette |
| palette | the command list; press `:` to open it |
| tree | the left pane with files and directories |
| executor | the right pane, a Bash shell used to run commands |
| placeholder | `{{WB_DIR}}` or similar; Lattice fills it in |
| parameter | a value you type into a form before sending |
| register | a saved string, `WB_A`, `WB_B`, or `WB_C` |
| clipboard | the system copy/paste area |
| skeleton | a command whose name starts with `@`; it is inserted but not run |
| insert-only | pasted for review; press Enter yourself |
| snapshot | short help text shown with `p`; it is not executed |
| scope | a label shown in the command list; it does not change what runs |
| target | the pane that receives the command; normally the executor |

## Requirements

```text
Bash 4.4.23+ (Bash 5+ recommended)
tmux
GNU findutils (find with -printf)
a UTF-8 terminal
```

On macOS, install GNU findutils (`brew install findutils`) and make sure the
`find` command Lattice runs supports `-printf`.

`gobolt` is not required for Lattice.

## Try Lattice

From the repository root:

```bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

Lattice creates a tmux session with a file tree and command palette in the left
pane and a Bash executor in the right pane. The executor is a new Bash
process started with its own rc file. It does not read `~/.bashrc`. Starting
Lattice from an interactive shell does not carry that shell's aliases, functions,
shell options, or non-exported variables into the executor.

To use your own shell startup in the executor, create a custom rc and point
`LATTICE_EXECUTOR_RC` at it; see [Configuration](configuration.md#executor-startup).
The default executor rc is intentionally minimal: a prompt, bracketed paste, and
the `eg` helper.

## First five minutes

```text
:        (palette) open the command palette
/        (palette) search commands in the palette
Enter    (palette) send the selected command
@name    (palette) insert a command skeleton without running it
@a/@b/@c (tree) store the selected tree path in register A / B / C
Ctrl-t   pin the selected command to the top
R        reload the command list
p        preview the selected command (or right-click)
Ctrl-g   quit (closes the session when Lattice owns it)
```

For the complete key list, the reasons behind the bindings, and the source
files to edit, see [Keybindings](keybindings.md).

The directory currently open in the tree is available as `{{WB_DIR}}`. The
selected file, if any, is `{{WB_FILE}}`; it is empty when a directory is
selected. Registers `{{WB_A}}`, `{{WB_B}}`, `{{WB_C}}`, and the current
clipboard `{{WB_CLIP}}` are available as well. Selecting a subdirectory does not
change `{{WB_DIR}}` until you enter it.

To fill a register, select a file or directory in the tree and press `@` then
`a`, `b`, or `c`. To fill it from the system clipboard, press `Ctrl-b` then `a`,
`b`, or `c` from any pane. See
[Registers and clipboard](registers.md) for exact steps and an example.

Pipeline skeletons are a first-class part of the palette. Type the left side of
a pipeline in the executor, move to the TUI, then insert `@grep`, `@awk`,
`@sort`, or another fragment. The fragment is insert-only, so review the
finished pipeline before pressing Enter. See [Pipeline skeletons](pipelines.md).

## Demos

![Lattice file tree navigation](../../images/demos/lattice-tree-navigation.gif)

![Lattice command palette search](../../images/demos/lattice-palette-search.gif)

![Lattice parameter form](../../images/demos/lattice-parameter-form.gif)

## Guide

- [Try Lattice and the tmux layout](start.md)
- [Keybindings and where to change them](keybindings.md)
- [The command palette](palette.md)
- [The file tree](tree.md)
- [Opening files and editors](editors.md)
- [Defining commands](commands.md)
- [Command kinds and examples](builtin-commands.md)
- [Pipeline skeletons](pipelines.md)
- [Parameters and placeholders](parameters.md)
- [Recent commands and history](history.md)
- [Registers and clipboard](registers.md)
- [Configuration](configuration.md)
- [Security and trust](security.md)
- [tmux integration](tmux.md)
- [Troubleshooting](troubleshooting.md)

The repository also keeps the implementation notes in
[`src/lattice_bash/DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/src/lattice_bash/DEVELOP.md).
