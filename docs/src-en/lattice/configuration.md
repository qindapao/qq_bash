# Configuration

Lattice works without any environment variables. The defaults are:

```text
state directory     ~/.lattice
base commands       src/lattice_bash/config/commands.conf
user commands       ~/.lattice/commands.user.conf
history cap         512
editor              first of vim, vim.exe, gvim, gvim.exe on PATH
executor            the built-in minimal rc
```

The state directory holds your commands, history, saved order, registers, and
environment files. The base command file is read from the repository and is not
copied automatically.

## Moving state: the two launch variables

You normally need only these two variables, and only when relocating or isolating
Lattice state (for example on a USB stick):

| Variable | Value | Example |
|---|---|---|
| `LATTICE_STATE_DIR` | directory for state files | `/mnt/usb/.lattice` |
| `LATTICE_CONFIG` | base command file used by this Lattice | `/mnt/usb/.lattice/commands.conf` |

`LATTICE_CONFIG` must exist. Copy the repository's `commands.conf` there once.
If the file is missing, Lattice falls back to a single `list directory` command.

A complete portable launcher:

```bash
#!/usr/bin/env bash
set -euo pipefail

usb=${LATTICE_USB:-$HOME/qq_bash-usb}
state="$usb/.lattice"
repo=/path/to/qq_bash

mkdir -p "$state" || exit 1
if [[ ! -f "$state/commands.conf" ]] ; then
    cp "$repo/src/lattice_bash/config/commands.conf" "$state/commands.conf" || exit 1
fi

LATTICE_STATE_DIR="$state" \
LATTICE_CONFIG="$state/commands.conf" \
    "$repo/src/lattice_bash/lattice.sh" --root "${1:-$PWD}"
```

All other Lattice variables are optional.

## Persistent settings

Two trusted Bash files are loaded at startup:

```text
~/.lattice/env.conf
~/.lattice/env.d/<machine-id>.conf
```

`env.conf` applies to every machine. `env.d/<machine-id>.conf` applies only to
that machine. Use `./src/lattice_bash/lattice.sh --machine-id` to print the
machine ID and the paths Lattice will use. Explicit environment variables win
over both files.

A complete `env.conf` example. Remove the lines you do not need:

```bash
# ~/.lattice/env.conf

# Editor used by the file tree and executor helpers.
LATTICE_EDITOR=vim

# Optional: only when the tree needs a full launcher command.
# The default is derived from LATTICE_EDITOR.
# LATTICE_OPEN_CMD='gvim --remote-silent'

# History entries kept in history.tsv (default: 512).
LATTICE_HISTORY_LIMIT=512

# Optional: use your own executor startup file.
# Create the file first, then uncomment.
# LATTICE_EXECUTOR_RC="$HOME/.lattice/executor.rc"
```

For a state directory shared between machines, put the editor choice for one
machine in its own file:

```bash
# ~/.lattice/env.d/<machine-id>.conf
LATTICE_EDITOR=gvim
```

Precedence is:

```text
explicit environment
> env.d/<machine-id>.conf
> env.conf
> built-in defaults
```

## Editor variables

These are two different systems:

- `LATTICE_EDITOR` and `LATTICE_OPEN_CMD` are Lattice settings for the file tree
  and the executor's open-file helpers.
- `EDITOR` and `PAGER` are standard shell variables used only by the built-in
  palette commands `edit file` and `view file`. They are evaluated in the
  executor, not by Lattice. If unset, those commands use `vi` and `less`.

Setting `LATTICE_EDITOR` does not change the built-in `edit file` command, and
setting `EDITOR` does not change the file tree. See
[Opening files and editors](editors.md) for the full table and examples.

## Executor startup

The executor is a separate Bash process started with:

```bash
bash --noprofile --rcfile <executor-rc> -i
```

It does not read `~/.bashrc`. Starting Lattice from an interactive shell does not
give the executor that shell's aliases, functions, or shell options; exported
environment variables may be inherited, but do not rely on that for shell setup.
The default rc only sets the prompt, enables bracketed paste, and defines `eg`.

To use your own aliases, functions, `EDITOR`/`PAGER`, or `~/.bashrc`, create a
custom rc and point `LATTICE_EXECUTOR_RC` at it:

```bash
# ~/.lattice/env.conf
LATTICE_EXECUTOR_RC="$HOME/.lattice/executor.rc"
```

```bash
# ~/.lattice/executor.rc

# Load Lattice's default prompt/bracketed-paste helpers first.
. /path/to/qq_bash/src/lattice_bash/executor/rc.sh

# Then add your own startup.
export EDITOR=vim
export PAGER=less
# . "$HOME/.bashrc"
```

Do not edit the repository's `src/lattice_bash/executor/rc.sh` for personal
settings. The custom rc above is the supported override.

## Commands

Add commands to `~/.lattice/commands.user.conf`; do not edit the shipped
`commands.conf` unless you intend to replace it. The shipped
[`commands.user.example.conf`](https://github.com/qindapao/qq_bash/blob/main/src/lattice_bash/config/commands.user.example.conf)
is a complete annotated example. It is also reproduced in
[Complete user command example](example-commands.md). Copy it to
`~/.lattice/commands.user.conf` and remove what you do not need, or use it as a
reference.

After editing, press `R` in the palette or restart Lattice. There is no in-panel
add form. To edit the file:

```bash
vim ~/.lattice/commands.user.conf
```

`commands.disabled` holds disabled command names, and `command-order.tsv` holds
the saved palette order. They are maintained by Lattice; edit them by hand only
when necessary.
