# Try qq_bash

After the checkout and requirements are ready, start with whichever part
interests you.

## Try Lattice

From the repository root:

```bash
./src/lattice_bash/lattice.sh --root "$PWD"
```

Lattice starts a tmux session with a file tree and command palette on the left
and an ordinary Bash executor on the right. The palette is the part to try
first: store the commands you already retype, then add the file or directory
context from the tree.

Useful keys inside the workbench:

```text
:        open the command palette
/        search commands
Enter    send the selected command (parameterized commands open a form first)
@name    (palette) insert a command skeleton without executing it
@a/@b/@c (tree) store the selected tree path in register A / B / C
Ctrl-t   pin the selected command to the top
R        reload the command list
p        preview the selected command
Ctrl-g   quit Lattice (closes the session when Lattice owns it)
```

The complete key list, the reasons behind the bindings, and the source files to
edit are in [Keybindings](lattice/keybindings.md).

For configuration, tmux integration, and the security model, see the
[Lattice user guide](lattice/README.md).

## Try strafe_bash

```bash
./src/strafe_bash/strafe_bash.sh
```

The game is designed for a real terminal. Choose a plane with `1`-`4`, then press
Enter or Space to start. Press `Q` to quit. Run
`./src/strafe_bash/strafe_bash.sh -h` for options and controls.

## Next steps

- [Lattice user guide](lattice/README.md)
- [Pipeline skeletons](lattice/pipelines.md)
- [Bash library guide](library/README.md)
- The repository's developer documentation for architecture, performance, and
  testing details.
