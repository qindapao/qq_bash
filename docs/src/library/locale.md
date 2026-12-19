# Locale requirements

Bash string operations are locale-sensitive. The library uses two different
requirements:

```text
LC_CTYPE=UTF-8    ${#s} and ${s:i:1} operate on characters, not bytes
LC_COLLATE=C      [[ a < b ]] uses deterministic ASCII byte order
LC_ALL            overrides every other LC_* category
```

`grammar_set_locale` checks whether Bash really sees UTF-8 characters. When
`LC_ALL` is empty, it can set `LC_COLLATE=C` and choose an available UTF-8
`LC_CTYPE`. When `LC_ALL` is already set, it warns and leaves the caller's
environment alone instead of silently changing it.

`grammar.sh` calls this function at load time. Any module that loads
`grammar.sh` (including `str.sh`, `x.sh`, and `xo.sh`) therefore runs this check
automatically when loaded; you do not need to call it yourself. If `LC_ALL` is
set to a non-empty value, the first module load prints a warning.

Functions that explicitly need byte semantics use a function-local
`LC_ALL=C`, for example `str_bytes` and ASCII array sorting.

## A reference environment

These are examples, not values the library forces:

```bash
unset LC_ALL
export LC_CTYPE=C.UTF-8
export LC_COLLATE=C
export TERM=xterm-256color
export PATH=/usr/bin:/bin:$PATH
export TMPDIR=/tmp
```

Verify that `C.UTF-8` exists with `locale -a`; otherwise use an installed UTF-8
locale such as `en_US.UTF-8`.

Pure-ASCII applications can ignore the UTF-8 requirement for strings, but
locale-dependent sorting still needs a deliberate choice. On Windows/MSYS2, do
not put raw CR or NUL in keys or values; see the CR test and the repository's
`DEVELOP.md`.
