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
current shell. Redirect stdout if the caller needs quiet loading.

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
- [Data, binary, and snapshots](modules.md)
- [Locale requirements](locale.md)
- [Testing](testing.md)

The library is reusable, but it is not a general-purpose replacement for a
Bash standard library. The most complete design notes are in
[`DEVELOP.md`](https://github.com/qindapao/qq_bash/blob/main/DEVELOP.md).
