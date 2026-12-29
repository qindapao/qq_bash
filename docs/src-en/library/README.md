# Bash library

`qq_bash` includes a small standard library under `src/bashlib/`. Everything is
ordinary Bash. The dot command (`.`) loads a file into the current shell:

```bash
. ./src/bashlib/grammar.sh
. ./src/bashlib/var.sh
. ./src/bashlib/str.sh
. ./src/bashlib/array.sh
. ./src/bashlib/float.sh
. ./src/bashlib/binary.sh
. ./src/bashlib/x.sh
. ./src/bashlib/xe.sh
. ./src/bashlib/xj.sh
. ./src/bashlib/data.sh
. ./src/bashlib/xo.sh
. ./src/bashlib/xoe.sh     # optional xo snapshots
```

Loading `grammar.sh` (directly or through another module) prints the detected
`BASH_GRAMMAR` table to stdout. It also sets `shopt -s globasciiranges` in the
current shell and calls `grammar_set_locale`. The other module loads in the
block are quiet. On Bash 5.3.9 the first load prints:

```console
$ . ./src/bashlib/grammar.sh
BASH_GRAMMAR:
    at_K_var_substitution => 1
    current_shell_process_replace => 1
    compgen_v => 1
    at_k_var_substitution => 1
    patsub_replacement => 1
$ . ./src/bashlib/var.sh
$ . ./src/bashlib/str.sh
$ . ./src/bashlib/array.sh
$ . ./src/bashlib/float.sh
$ . ./src/bashlib/binary.sh
$ . ./src/bashlib/x.sh
$ . ./src/bashlib/xe.sh
$ . ./src/bashlib/xj.sh
$ . ./src/bashlib/data.sh
$ . ./src/bashlib/xo.sh
$ . ./src/bashlib/xoe.sh
```

The feature values depend on the running Bash; see
[Data, binary, snapshots, and grammar](modules.md) for the keys. If loading must
be quiet, redirect the source command's stdout. This block is intentionally
silent (it prints nothing and returns 0):

```bash
. ./src/bashlib/str.sh >/dev/null
```

The redirect hides the table; locale warnings still go to stderr. Modules guard
against double loading, so loading the same module again is a no-op. Load each
module once in the shell that will use it.

## Calling contracts

Most helpers do not print their result. Results arrive through one of these
channels, as specified for each function:

- `REPLY`: a global string that value-returning helpers overwrite. Read it
  immediately; the next library call may overwrite it.
- An output array or variables named by the caller, as with `str_split` and
  `var_bitmap_unpack`.
- A mutated array, as with `array_sort` and `array_sorted_insert`.
- Exit status only, as with `str_is_decimal_int`,
  `var_is_associative_array`, and `float_compare`.

Do not wrap a helper that returns through `REPLY`, a named array, or named
variables in command substitution. `out=$(str_cut ...)` runs in a subshell, so
the caller's `REPLY` and arrays keep their old values. Call the function, then
copy the result:

```bash
. ./src/bashlib/str.sh >/dev/null
str_cut 'a:b:c' ':' -1
printf '%s\n' "$REPLY"
```

```console
$ . ./src/bashlib/str.sh >/dev/null
$ str_cut 'a:b:c' ':' -1
$ printf '%s\n' "$REPLY"
c
```

A zero exit status means the call completed; it does not always mean that a
value was found. Some helpers use the status as data (`float_compare`) or return
nonzero for "not found" (`str_grep_first_line`, `str_index_of`). Others return 0
even when the result is "not found"
(`array_index`). Read each function's contract before using its status in a
condition or under `set -e`.

Array and output-array arguments are variable names, not values. These helpers
create namerefs to the caller's variables. Name every variable passed by
reference as `<owner>__<tag>`, where `<owner>` is the function that declares and
owns the variable. For example, inside `my_func` use `my_func__items` and pass
that name to the helper. The owner prefix keeps the target name out of the
helper's local namespace and avoids circular-name-reference collisions; do not
use bare names such as `a`, `arr`, or `ret_arr` for those variables.

UTF-8 string operations need a UTF-8 `LC_CTYPE`; if `LC_ALL` is set, it overrides
the other locale settings. `grammar_set_locale` changes locale settings only
when `LC_ALL` is empty and warns otherwise. A few helpers deliberately use a
function-local `LC_ALL=C` for byte or ASCII semantics (`str_bytes`, ASCII array
sorting, and the `awk` call in `float_compare`); they do not change the caller's
locale. See [Locale requirements](locale.md).

Unless a page says otherwise (for example, `x_dump` prints a tree), the helpers
report results through `REPLY`, named variables/arrays, or status rather than
stdout.

## Modules

| File | Purpose |
|---|---|
| `grammar.sh` | Bash capability detection and locale checks |
| `var.sh` | indirection and variable helpers |
| `str.sh` | UTF-8 strings, cutting, escaping, width |
| `array.sh` | array helpers, binary-search insertion, joins |
| `float.sh` | floating-point helper functions |
| `binary.sh` | encode small binary files as `\xHH` text |
| `x.sh` | the `x` tree |
| `xe.sh` | tree helpers: graft, flatten, pop/shift, rebuild |
| `xj.sh` | JSON conversion through the optional `gobolt` command |
| `data.sh` | lightweight array, associative-array, and tree containers |
| `xo.sh` | object system, classes, pools, mixins |
| `xoe.sh` | optional `xo_save` / `xo_load` snapshots |

## Start with the important modules

- [The `x` tree](x/README.md)
- [The `xo` object system](xo/README.md)
- [String, array, var, and float helpers](utilities.md)
- [Data, binary, snapshots, and grammar](modules.md)
- [Locale requirements](locale.md)
- [Testing](testing.md)

The library is reusable, but it is not a general-purpose replacement for a
Bash standard library. The most complete design notes are in
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md).
