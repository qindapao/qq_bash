# The file tree

The left pane starts in the project root passed with `--root`. It is a navigation
list, not a file manager: it does not preview file contents or provide delete,
rename, or copy-file operations.

## Tree keys

```text
j / k / arrows    move
Home / End         first / last entry
Enter              enter a directory, or open a file in the editor
h / Backspace      go to the parent directory
r                  refresh the directory listing
.                  toggle hidden files
o                  open the directory in the system file manager
y                  copy the selected path to the clipboard (clip.exe, pbcopy, wl-copy, or xclip)
@a / @b / @c       copy the selected full path to register A / B / C (press @, then a/b/c)
/                  filter names in the current tree
:                  switch to the command palette
H                  show command history
Ctrl-r             focus recent commands
R                  reload commands
?                  open help
Ctrl-g             quit
```

## Mouse

A single click selects a row. Double-clicking a directory enters it; double-
clicking `..` goes to the parent; double-clicking a file opens it with
`LATTICE_OPEN_CMD`. Enter on a file does the same.

The wheel scrolls the viewport without changing the selected entry. A list that
fits on one page ignores the wheel. The executor pane keeps tmux copy mode for
its own history and selection.

## Context passed to commands

The directory currently open in the tree is `{{WB_DIR}}`. The selected file is
`{{WB_FILE}}`; it is empty when a directory is selected. Selecting a subdirectory
does not change `{{WB_DIR}}` until you enter it. The commands themselves are
normal shell commands; see [Defining commands](commands.md).
For the three different editor-opening modes in the tree, executor, and command
palette, see [Opening files and editors](editors.md).

## Paths and display

Long names are truncated in the row; the footer shows the full selected path.
The tree does not wrap names because wrapping breaks the one-entry-per-row model.
The executor prompt uses `PROMPT_DIRTRIM=2` for deep directories.
