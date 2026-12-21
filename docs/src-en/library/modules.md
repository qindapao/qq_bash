# Data, binary, and snapshots

## Dataclasses (`data.sh`)

`data.sh` provides lightweight containers that are not `xo` objects. A handle is
a global Bash variable with one of four kinds:

```text
ARR     indexed array
ASSOC   associative array
DTREE   x tree with an object root
ATREE   x tree with an array root
```

Create a handle and read it from `REPLY`:

```bash
xo_data_born_arr; handle=$REPLY
xo_data_born_assoc
xo_data_born_dtree
xo_data_born_atree

xo_data_is_live "$handle"
xo_data_type "$handle"; printf '%s\n' "$REPLY"
xo_data_bury "$handle"
```

A handle has one owner. Do not put a dataclass handle inside another dataclass
container or unset a handle directly; the owner must call `xo_data_bury`.
`xo_data_clear` removes every live dataclass and is intended for tests or
shutdown.

## Binary (`binary.sh`)

`binary_save FILE` reads a small regular file and puts a `\xHH`-encoded ASCII
string in `REPLY`. `binary_recover SEQUENCE DESTINATION` writes it back.

```bash
binary_save ./icon.bin; binary_recover "$REPLY" ./copy.bin
```

This is for small data when you do not want an external encoder; it is not a
replacement for base64 on large files. `binary_recover` only promises to decode
`binary_save` output, not arbitrary escaping sequences.

## Snapshots (`xoe.sh`)

`xoe.sh` is optional and adds `xo_save` / `xo_load`. Source the class files and
run `xo_init` before saving or loading:

```bash
. ./src/bashlib/xoe.sh
xo_save ./snapshot
xo_load ./snapshot
```

The default directory is `./xo_save`. Classes can implement `save_state` and
`load_state`; named user hooks can also be passed to both functions. Snapshots
store runtime data, not class code or functions. If the snapshot contains
dataclasses, source `data.sh` before `xo_load`.

`xo_load` clears the current runtime before restoring and is not atomic or
rollback-safe. Use it in a fresh shell or after `xo_init`, not as a hot reload.
`xo_save_declare` and `xo_load_declare` are the hook helpers for extra files.
