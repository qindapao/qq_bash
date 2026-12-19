# Configuration and portable state

Lattice keeps user data outside the repository by default:

```text
~/.lattice/
├── commands.user.conf
├── commands.disabled
├── command-order.tsv
├── history.tsv
├── env.conf
├── env.d/
│   └── <machine-id>.conf
├── wb-register-A
├── wb-register-B
├── wb-register-C
└── wb-clip
```

The base command list is loaded from the repository by default:
`src/lattice_bash/config/commands.conf`. It is not copied into `~/.lattice`
automatically. Add your commands in `commands.user.conf`. If you set
`LATTICE_CONFIG` to a custom file, copy the base file there first; if that file
is missing, Lattice loads only one fallback command, `list directory`.

Use `--machine-id` to print this machine's ID and the paths Lattice will use:

```bash
./src/lattice_bash/lattice.sh --machine-id
```

`commands.user.conf` holds your additions and overrides, `commands.disabled`
holds disabled command names, and `command-order.tsv` holds the palette order.
The repository's `config/commands.user.example.conf` is a complete annotated
example, but it is not loaded automatically. Copy it to `commands.user.conf` or
use it as a reference for your own file.

## Environment files

`env.conf` is shared by every machine. `env.d/<machine-id>.conf` applies only to
that machine. Both are Bash files that you trust; Lattice reads them when it
starts.

Typical machine values:

```bash
LATTICE_EDITOR=gvim
# Optional: only when the editor needs non-default arguments.
LATTICE_OPEN_CMD='gvim --remote-silent'
```

If `LATTICE_EDITOR` is unset, Lattice tries `vim`, `vim.exe`, `gvim`, and
`gvim.exe` in that order. `LATTICE_OPEN_CMD` is derived from the selected
editor unless explicitly set; only `gvim`/`gvim.exe` receive
`--remote-silent`. See [Opening files and editors](editors.md) for the tree and
executor differences.

Use an absolute path for an editor that is not on `PATH`, or a command name for
a normal `PATH` lookup. Do not overwrite `PATH`; prepend or append instead:

```bash
export PATH="/your/tools:$PATH"
```

## Which setting wins

If the same setting appears in more than one place, the first one in this list
wins:

```text
explicit environment variables
machine-specific env.d file
shared env.conf
built-in defaults
```

Common settings include:

```text
LATTICE_STATE_DIR       user state directory
LATTICE_CONFIG          base commands file
LATTICE_USER_COMMANDS_FILE  user command file
LATTICE_HISTORY_LIMIT   history entry cap, default 512
LATTICE_EDITOR          editor executable used by open-file
LATTICE_OPEN_CMD        full editor launcher command
LATTICE_MACHINE_ID      override the detected machine ID
```

## Portable USB layout

A portable launcher can point `LATTICE_STATE_DIR` and `LATTICE_CONFIG` onto a
USB stick. The base file must exist at the new `LATTICE_CONFIG` path; copy it
once. Use inline environment assignments so they apply only to Lattice:

```bash
cp /path/to/qq_bash/src/lattice_bash/config/commands.conf \
   "$usb/.lattice/commands.conf"

LATTICE_STATE_DIR="$usb/.lattice" \
LATTICE_CONFIG="$usb/.lattice/commands.conf" \
    /path/to/qq_bash/src/lattice_bash/lattice.sh \
    --root "$root" --session "lattice-$(date +%s)"
```

Do not point `LATTICE_CONFIG` back at the repository's `commands.conf`; that file
is a shipped base example. Copy and maintain your own configuration.

## Editing commands

```bash
$EDITOR ~/.lattice/commands.user.conf
```

Then press `R` in the palette or restart Lattice. There is no in-panel add form.
The optional `src/lattice_bash/config/commands.user.example.conf` is a complete,
commented example; it is not loaded automatically.

## Machine ID

The machine ID is derived from `/etc/machine-id` when available, otherwise from
the Windows machine GUID or the hostname. It is not cached in the portable state
directory, because that directory may be shared across machines.
