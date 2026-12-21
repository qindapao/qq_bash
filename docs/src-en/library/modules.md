# Data, binary, snapshots, and grammar

This page covers the supporting modules. For strings, arrays, variables, and
floats, see [utilities.md](utilities.md). The `x` and `xo` systems have their own
pages: [the `x` tree](x/README.md) and [the `xo` object system](xo/README.md).

These helpers generally report through `REPLY`, caller-named variables, or the
exit status; see the general calling contracts in [Bash library](README.md).
Each example has a runnable `bash` block followed by a `console` transcript of
the same commands. Transcript lines starting with `$` are commands; a `>` line
continues the previous command. Calls that return through `REPLY`, mutate an
array, or write files print nothing themselves, so examples that need to show a
result follow the call with `printf`, `declare -p`, or a comparison command.
Examples assume the repository root as the current directory.

## Grammar and diagnostics (`grammar.sh`)

`grammar.sh` is loaded by the other modules and may also be sourced directly.
Loading it has these side effects in the current shell:

- It sets `shopt -s globasciiranges`.
- It builds the readonly associative array `BASH_GRAMMAR` and prints a
  `BASH_GRAMMAR:` table to stdout.
- It calls `grammar_set_locale`.

The table values are feature flags: `1` means available in the running Bash,
`0` means unavailable. Current keys are:

| Key | Meaning |
|---|---|
| `current_shell_process_replace` | `${ command; }` current-shell process replacement (Bash 5.3+) |
| `at_K_var_substitution` | `${var@K}` variable substitution (Bash 5.1+) |
| `at_k_var_substitution` | `${var@k}` variable substitution (Bash 5.2+) |
| `patsub_replacement` | the `patsub_replacement` shell option is supported |
| `compgen_v` | `compgen -V` array export (Bash 5.3+) |

The key set and table order can change as support is added. To load without
printing the table, redirect the source command's stdout; locale and error
messages still go to stderr. This block is intentionally silent:

```bash
. ./src/bashlib/grammar.sh >/dev/null
```

### `grammar_set_locale`

Takes no arguments. It reads the current locale environment and sets no
`REPLY`.

- If `LC_ALL` is non-empty, it prints a `LOCALE OVERRIDE DETECTED` warning with
  a tag and call stack to stderr, leaves the locale settings unchanged, and
  returns 0.
- Otherwise it exports `LC_COLLATE=C`. If Bash does not see `中` as one
  character, it probes the installed UTF-8 locales and exports `LC_CTYPE` to an
  available one. If none is found, it warns and returns 0.

The function returns 0 even when it only warns. `grammar.sh` calls it at load;
call it again only after changing locale environment variables yourself.

```bash
unset LC_ALL LANG
export LC_CTYPE=C
. ./src/bashlib/grammar.sh >/dev/null
grammar_set_locale
printf 'LC_COLLATE=%s LC_CTYPE=%s\n' "$LC_COLLATE" "$LC_CTYPE"
```

```console
$ unset LC_ALL LANG
$ export LC_CTYPE=C
$ . ./src/bashlib/grammar.sh >/dev/null
$ grammar_set_locale
$ printf 'LC_COLLATE=%s LC_CTYPE=%s\n' "$LC_COLLATE" "$LC_CTYPE"
LC_COLLATE=C LC_CTYPE=C.UTF8
```

The chosen UTF-8 locale name depends on the installed locales (`C.UTF8` was
chosen on the system used for these examples).

### `grammar_detect`

Takes no arguments and prints the `BASH_GRAMMAR` table. `grammar.sh` runs it
while loading and then makes `BASH_GRAMMAR` readonly. Do not call it again after
loading; assignments to the readonly table fail. Use the `BASH_GRAMMAR` array to
inspect the detected features.

### `die TAG MESSAGE ...`

Prints `[TAG] MESSAGE ...` and a `Call stack:` block with function names and
source locations to stderr. It writes no `REPLY` and returns the status of its
final write (normally 0); it does not exit the shell. Library callers use it as
a diagnostic and then return their own error status. To show only its first line
in a test:

```bash
. ./src/bashlib/grammar.sh >/dev/null
die DEMO 'something failed' 2>&1 | head -n 1
```

```console
$ . ./src/bashlib/grammar.sh >/dev/null
$ die DEMO 'something failed' 2>&1 | head -n 1
[DEMO] something failed
```

## Dataclasses (`data.sh`)

`data.sh` provides lightweight containers that are not `xo` objects. A handle is
a global Bash variable with one of four kinds:

```text
ARR     indexed array
ASSOC   associative array
DTREE   x tree with an object root
ATREE   x tree with an array root
```

Handles are named `ARR_1`, `ASSOC_2`, `DTREE_3`, and so on. The sequence number
is shared by all kinds and is not reset by burying handles or by
`xo_data_clear`. Do not create your own variables with these names. Handles are ordinary shell variables: use
them directly or through a nameref such as `declare -n ref="$handle"`. Tree
handles are passed to the normal `x` functions; see [the `x` tree](x/README.md).

### `xo_data_born KIND`

Creates one dataclass of kind `ARR`, `ASSOC`, `DTREE`, or `ATREE`. Writes the new
handle to `REPLY`; returns 0, or 1 for an unknown kind or a handle collision
(a diagnostic is printed to stderr). The four convenience wrappers take no
arguments and pass the kind: `xo_data_born_arr`, `xo_data_born_assoc`,
`xo_data_born_dtree`, and `xo_data_born_atree`.

### `xo_data_born_arr`, `xo_data_born_assoc`, `xo_data_born_dtree`, `xo_data_born_atree`

No arguments. Each is a shortcut for the matching `xo_data_born KIND`. Writes
the handle to `REPLY`; returns 0 on success and 1 on failure. For `DTREE` and
`ATREE`, the resulting handle is an initialized `x` tree root.

### `xo_data_bury HANDLE`

Destroys one live dataclass and unsets its handle variable. Returns 0 on success
and 1 for an unknown handle (with a diagnostic on stderr). It writes no `REPLY`.
A handle can be buried only once; repeated burial fails.

### `xo_data_is_live HANDLE`

Returns 0 when `HANDLE` is live and 1 otherwise. It writes no `REPLY`; use the
status, not the old value of `REPLY`.

### `xo_data_type HANDLE`

Writes `ARR`, `ASSOC`, `DTREE`, or `ATREE` to `REPLY` and returns 0 when the
handle is live. For an unknown or buried handle it writes an empty `REPLY` and
returns 1.

### Ownership contract

A handle has exactly one owner. Do not put a dataclass handle inside another
dataclass container, and do not unset a handle variable directly; the owner must
call `xo_data_bury`. `xo_data_clear` removes every live dataclass and is
intended for tests or shutdown, not for hot paths.

### `xo_data_clear`

Takes no arguments. Unsets every live dataclass variable and empties the pool;
returns 0. It sets no `REPLY`.

### Dataclass examples

A basic indexed array, its type, and its life cycle:

```bash
. ./src/bashlib/data.sh >/dev/null
xo_data_born ARR
handle=$REPLY
printf 'handle=%s\n' "$handle"
declare -n fields=$handle
fields=(a b)
printf 'values=%s\n' "${fields[*]}"
xo_data_type "$handle"
printf 'type=%s\n' "$REPLY"
xo_data_bury "$handle"
xo_data_is_live "$handle"; printf 'live rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/data.sh >/dev/null
$ xo_data_born ARR
$ handle=$REPLY
$ printf 'handle=%s\n' "$handle"
handle=ARR_1
$ declare -n fields=$handle
$ fields=(a b)
$ printf 'values=%s\n' "${fields[*]}"
values=a b
$ xo_data_type "$handle"
$ printf 'type=%s\n' "$REPLY"
type=ARR
$ xo_data_bury "$handle"
$ xo_data_is_live "$handle"; printf 'live rc=%s\n' "$?"
live rc=1
```

Tree handles use the `x` API with `{key}$X` and `[index]$X` paths:

```bash
. ./src/bashlib/data.sh >/dev/null
xo_data_born_dtree
tree=$REPLY
printf 'tree=%s\n' "$tree"
x_insert "$tree" "{a}$X" one
x_get_leaf "$tree" "{a}$X"
printf '%s\n' "$REPLY"
xo_data_born_atree
arr_tree=$REPLY
printf 'arr_tree=%s\n' "$arr_tree"
x_insert "$arr_tree" "[0]$X" zero
x_get_leaf "$arr_tree" "[0]$X"
printf '%s\n' "$REPLY"
```

```console
$ . ./src/bashlib/data.sh >/dev/null
$ xo_data_born_dtree
$ tree=$REPLY
$ printf 'tree=%s\n' "$tree"
tree=DTREE_1
$ x_insert "$tree" "{a}$X" one
$ x_get_leaf "$tree" "{a}$X"
$ printf '%s\n' "$REPLY"
one
$ xo_data_born_atree
$ arr_tree=$REPLY
$ printf 'arr_tree=%s\n' "$arr_tree"
arr_tree=ATREE_2
$ x_insert "$arr_tree" "[0]$X" zero
$ x_get_leaf "$arr_tree" "[0]$X"
$ printf '%s\n' "$REPLY"
zero
```

`xo_data_clear` removes all handles:

```bash
. ./src/bashlib/data.sh >/dev/null
xo_data_born_arr
xo_data_born_assoc
xo_data_clear
xo_data_is_live ARR_1; printf 'ARR_1 live rc=%s\n' "$?"
```

```console
$ . ./src/bashlib/data.sh >/dev/null
$ xo_data_born_arr
$ xo_data_born_assoc
$ xo_data_clear
$ xo_data_is_live ARR_1; printf 'ARR_1 live rc=%s\n' "$?"
ARR_1 live rc=1
```

## Binary (`binary.sh`)

`binary_save` reads a small regular file and puts a `\xHH`-encoded ASCII string
in `REPLY`, so every byte occupies four characters (for example, byte `0x41` is
`\x41`). `binary_recover` writes the sequence back as bytes. NUL bytes and all
of `0x00`–`0xff` round-trip.

### `binary_save FILE`

`FILE` must be a readable regular file. Writes the encoded sequence to `REPLY`;
returns 0 on success and 1 when the file is missing, unreadable, or not a regular
file (a directory, FIFO, or device is rejected). An empty file is valid and
gives an empty `REPLY`.

### `binary_recover SEQUENCE DESTINATION`

Writes the decoded bytes to `DESTINATION`, creating or truncating it. Returns
the status of the underlying `printf` write: 0 on success, nonzero when the
target cannot be opened or written. It writes no `REPLY`.

This is for small data when you do not want an external encoder; it is not a
replacement for base64 on large files. Encoding uses a Bash loop and a variable
four times the file size, so use `base64`, `xxd`, or file streams for large
binaries. `binary_recover` only promises to decode output produced by
`binary_save`; it passes the string to `printf '%b'`, which also interprets
other escapes (for example, `\c` truncates output), so do not treat it as a
general-purpose decoder for untrusted input.

```bash
. ./src/bashlib/binary.sh >/dev/null
tmp=$(mktemp -d)
printf 'A\0B' > "$tmp/sample.bin"
binary_save "$tmp/sample.bin"
printf 'encoded=%s\n' "$REPLY"
binary_recover "$REPLY" "$tmp/copy.bin"
cmp -s "$tmp/sample.bin" "$tmp/copy.bin"
printf 'same=%s\n' "$?"
rm -rf "$tmp"
```

```console
$ . ./src/bashlib/binary.sh >/dev/null
$ tmp=$(mktemp -d)
$ printf 'A\0B' > "$tmp/sample.bin"
$ binary_save "$tmp/sample.bin"
$ printf 'encoded=%s\n' "$REPLY"
encoded=\x41\x00\x42
$ binary_recover "$REPLY" "$tmp/copy.bin"
$ cmp -s "$tmp/sample.bin" "$tmp/copy.bin"
$ printf 'same=%s\n' "$?"
same=0
$ rm -rf "$tmp"
```

## Snapshots (`xoe.sh`)

`xoe.sh` is optional and adds `xo_save` / `xo_load`. It depends on `xo.sh` and
uses the class and object rules described in [the `xo` object system](xo/README.md).
Source the class files and run `xo_init` before saving or loading.

A snapshot directory contains:

```text
state.sh          format version and declare -g state
manifest.txt      format version and user-hook order
objects/<obj>/    files written by a class's save_state hook
hooks/<hook>/     files written by a user hook
```

Snapshots store runtime data, not class code or functions.

### `xo_save [DIR] [HOOK ...]`

Saves the current `xo` runtime (and the dataclass pool when `data.sh` was loaded)
to the snapshot directory `DIR`. `DIR` defaults to `$XO_SAVE_DEFAULT_DIR`
(`./xo_save`); when user hooks are given, supply `DIR` first because the first
argument is always the directory. It requires `xo_init` to have run. Writes no
`REPLY` and returns 0 on success or 1 if a precondition, directory creation,
write, or hook fails.

Remaining arguments are names of user hook functions. Each hook is called as
`HOOK save ROOT_DIR HOOK_DIR`. A save hook should write only files under its hook
directory; it should not modify the runtime state. An unknown hook name or a
hook returning nonzero makes `xo_save` fail.

### `xo_load [DIR] [HOOK ...]`

Restores a snapshot. The class files must be sourced and `xo_init` must have run;
the same user hooks must be passed in exactly the same order as for `xo_save`
(an empty hook list must stay empty). Writes no `REPLY` and returns 0 on success
or 1 on a version/manifest/hook/state validation failure.

`xo_load` first validates the snapshot header, manifest version, and hook list.
It then clears the current runtime (objects, the resource market, and
dataclasses), sources `state.sh`, runs the user load hooks, and calls each
class's load hook. Clearing happens before restoration, and a failure after that
point does not restore the previous runtime: loading is not atomic or
rollback-safe. Use a fresh shell or start from `xo_init`, not a hot reload.

If the snapshot contains dataclasses, source `data.sh` before calling `xo_load`.
`xoe` works without `data.sh` when the snapshot has no dataclasses.

### Class save/load hooks

A class can register `save_state` and `load_state` methods. For every object,
`xoe` calls the class's save or load hook with the object handle and the object's
directory under `objects/<obj>/`. Save hooks write files; load hooks restore
them. Normal class method and inheritance rules apply, so a class can inherit a
parent's hook when it does not define its own.

### `xo_save_declare FILE VAR ...`

Writes declarations for the named global variables to `FILE`, creating or
truncating it. The declarations use `declare -g` and preserve the variable's
type and value. Variables that do not exist or are readonly are skipped. Returns
0 on success and 1 if the file cannot be created or written. Writes no `REPLY`.

### `xo_load_declare FILE`

Sources `FILE` and returns the source status. If `FILE` is missing it prints a
diagnostic and returns 1. This function executes the file as shell code, so only
load files generated by the library or another trusted source.

### Snapshot examples

Saving and restoring an object:

```bash
. ./src/bashlib/xoe.sh >/dev/null

declare -gA TinyObj=(
    ["{CLS}$X"]=Tiny
    ["{SUP}$X"]=Base
    ["{FLT}$X"]=1
    [hp]=1
)
XO_CLASS_FLAT_OBJ_VARS[TinyObj]=1
XO_CLASS_METHODS[Tiny]='print born retire'
Tiny_born () { : ; }
Tiny_retire () { : ; }
Tiny_print () { : ; }

xo_init || exit 1
xo_obj_born_named OBJ_tiny Tiny || exit 1
obj=$REPLY
declare -n self=$obj
self[hp]=42

tmp=$(mktemp -d)
xo_save "$tmp/snap"
self[hp]=99
xo_load "$tmp/snap"
printf 'hp=%s pool=%s\n' "${self[hp]}" "${XO_OBJ_POOL[$obj]}"
rm -rf "$tmp"
```

```console
$ . ./src/bashlib/xoe.sh >/dev/null
$ declare -gA TinyObj=(
>     ["{CLS}$X"]=Tiny
>     ["{SUP}$X"]=Base
>     ["{FLT}$X"]=1
>     [hp]=1
> )
$ XO_CLASS_FLAT_OBJ_VARS[TinyObj]=1
$ XO_CLASS_METHODS[Tiny]='print born retire'
$ Tiny_born () { : ; }
$ Tiny_retire () { : ; }
$ Tiny_print () { : ; }
$ xo_init || exit 1
$ xo_obj_born_named OBJ_tiny Tiny || exit 1
$ obj=$REPLY
$ declare -n self=$obj
$ self[hp]=42
$ tmp=$(mktemp -d)
$ xo_save "$tmp/snap"
$ self[hp]=99
$ xo_load "$tmp/snap"
$ printf 'hp=%s pool=%s\n' "${self[hp]}" "${XO_OBJ_POOL[$obj]}"
hp=42 pool=Tiny
$ rm -rf "$tmp"
```

A user hook saves and restores extra globals with the declaration helpers:

```bash
. ./src/bashlib/xoe.sh >/dev/null
xo_init || exit 1
COUNTER=7
TEXT=hello
my_hook () {
    local mode=$1 root=$2 hook_dir=$3
    case "$mode" in
        save) xo_save_declare "$hook_dir/vars.sh" COUNTER TEXT ;;
        load) xo_load_declare "$hook_dir/vars.sh" ;;
    esac
}
tmp=$(mktemp -d)
xo_save "$tmp/snap" my_hook
COUNTER=99
TEXT=changed
xo_load "$tmp/snap" my_hook
printf 'COUNTER=%s TEXT=%s\n' "$COUNTER" "$TEXT"
rm -rf "$tmp"
```

```console
$ . ./src/bashlib/xoe.sh >/dev/null
$ xo_init || exit 1
$ COUNTER=7
$ TEXT=hello
$ my_hook () {
>     local mode=$1 root=$2 hook_dir=$3
>     case "$mode" in
>         save) xo_save_declare "$hook_dir/vars.sh" COUNTER TEXT ;;
>         load) xo_load_declare "$hook_dir/vars.sh" ;;
>     esac
> }
$ tmp=$(mktemp -d)
$ xo_save "$tmp/snap" my_hook
$ COUNTER=99
$ TEXT=changed
$ xo_load "$tmp/snap" my_hook
$ printf 'COUNTER=%s TEXT=%s\n' "$COUNTER" "$TEXT"
COUNTER=7 TEXT=hello
$ rm -rf "$tmp"
```

The declaration helpers can also be used directly:

```bash
. ./src/bashlib/xoe.sh >/dev/null
xo_init || exit 1
COUNTER=7
tmp=$(mktemp)
xo_save_declare "$tmp" COUNTER
COUNTER=99
xo_load_declare "$tmp"
printf '%s\n' "$COUNTER"
rm -f "$tmp"
```

```console
$ . ./src/bashlib/xoe.sh >/dev/null
$ xo_init || exit 1
$ COUNTER=7
$ tmp=$(mktemp)
$ xo_save_declare "$tmp" COUNTER
$ COUNTER=99
$ xo_load_declare "$tmp"
$ printf '%s\n' "$COUNTER"
7
$ rm -f "$tmp"
```

## Importing

The files guard against being loaded twice. Source each module once per shell.
`xoe.sh` is optional; source it only when snapshots are needed. `data.sh` is
optional for `xoe.sh` unless dataclasses are in the snapshot.
